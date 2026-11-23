# Architecture

How the program fits together and how it must behave. Roles are in [`plan.md`](plan.md).

## How it works

### Flow

```
BOOT
  config_read (Ellie): PDR, MBC, IBC
  charge = IBC; offline = 0
  event_loop (Jin)
    Enter pressed -> parse_command (Luis) -> dispatch (Herbie)
      offline and not R or Q -> offline rejection message
      C n -> add_charge(n)       S n, D n -> add_charge(2n)
      T n -> subtract_charge(3n)
      R   -> charge = IBC; reset_skip = 1
      Q   -> report_print if extras on; closing message; exit
      I   -> do_info if extras on, otherwise invalid
      X   -> toggle_extras (Victoria)
      invalid -> both invalid lines
      success and extras on -> record_event
    a second has passed -> tick (Herbie)
      elapsed + 1
      online and not reset_skip -> subtract_charge(PDR)
      reset_skip = 0
      print_telemetry (Jin), then reprint the prompt
      extras_after_tick
```

**Shared state.** In `.data`: `charge`, `IBC`, `PDR`, `MBC`, `elapsed`, `offline`, `reset_skip`, `command_buffer`, `extras_on`. The charge only changes through `add_charge` and `subtract_charge`.

## Code interface

### Procedures

Extras hooks return at once when `extras_on` is 0.

| Procedure | Owner | In | Out / effect |
|---|---|---|---|
| `config_read` | Ellie | | PDR, MBC, IBC stored; summary printed |
| `parse_positive` | Ellie | `$a0` = text | `$v0` = positive integer, or 0 |
| `parse_command` | Luis | `$a0` = line | `$v0` = letter or 0; `$v1` = n |
| `add_charge` | Luis | `$a0` = amount | `$v0` = 1 if capped (prints cap error) |
| `subtract_charge` | Chen | `$a0` = amount | `$v0` = 1 if newly offline (prints offline error) |
| `do_recharge` / `do_solar` / `do_dock` | Luis | `$a0` = n | `$v0` = 1 on success; confirmation only if not capped |
| `do_traverse` / `do_reset` | Chen | `$a0` = n | `$v0` = 1 on success; confirmation only if still online |
| `dispatch` | Herbie | `$a0` = letter, `$a1` = n | `$v0` = 1 if quit |
| `tick` | Herbie | | One second |
| `event_loop` / `print_telemetry` | Jin | | Polls keyboard and clock; prints telemetry |
| `toggle_extras` | Victoria | | Flips `extras_on`; prints `Extras enabled.` or `Extras disabled.` |
| `record_event` | Herbie (Victoria, Chen) | `$a0` = letter, `$a1` = change | Extras hook, from `dispatch` after a successful command: Victoria's counters, Chen's `flags_update` |
| `extras_after_tick` | Herbie (Ellie, Luis, Chen, Victoria) | `$a0` = drain this second | Extras hook, from `tick`: `gauge_update`, `forecast_update`, `flags_update`, `report_update` |
| `do_info` | Chen (Luis) | | Extras hook, from `dispatch` on `I`: status output, then `forecast_print` |
| `report_print` | Victoria (Luis) | | Extras hook, from `do_quit`: mission report with the forecast |

### Register conventions

- Arguments in `$a0` to `$a3`, results in `$v0` and `$v1`; `$t` registers can be overwritten by any call.
- Save `$ra` (and any `$s` you change) on the stack in procedures that call `jal`.
- Prefix internal labels with the procedure name (`add_charge_capped:`).
- Never reword the required messages.

## Behaviour

### Rules

- **Telemetry prints every second.** After each line, the prompt and anything already typed are printed again.
- **Invalid input always prints both lines:** `Invalid command. Use C n | S n | D n | T n | R | Q.` then `n should be positive`.
- **IBC > MBC** asks for IBC again and keeps the first two values.
- **Offline marker** has two spaces: `0/20  -- ROVER OFFLINE --`.
- **Extras** are off by default and toggled with the `X` command, which prints `Extras enabled.` or `Extras disabled.`. Work on extras starts only once the core passes the sample scenario.
- **`command_buffer`** holds the typed line null-terminated, with no newline.

### Sample scenario (PDR 2, MBC 20, IBC 8, extras off)

Telemetry also prints for the seconds in between; these lines must match exactly.
A test only passes after running it in MARS, not from reading the expected output.

| Time / input | Expected output | Why |
|---|---|---|
| Startup 2, 20, 8 | `Configuration accepted. PDR = 2, MBC = 20, IBC = 8` | Values as entered |
| 3 s idle | `[t=00:03] Charge: 2/20` | 8 - 3x2 = 2 |
| `C 6` | `Recharge accepted: +6 units.` then `[t=00:04] Charge: 6/20` | 2 + 6 - 2 = 6 |
| `S 3` | `Solar array aligned: +6 units.` then `[t=00:05] Charge: 10/20` | 6 + 6 - 2 = 10 |
| `D 2` | `Docked at charging station: +4 units.` then `[t=00:06] Charge: 12/20` | 10 + 4 - 2 = 12 |
| `T 2` | `Traverse executed: -6 units.` then `[t=00:07] Charge: 4/20` | 12 - 6 - 2 = 4 |
| `C 30` | `Error, maximum battery capacity reached! Capped to the Max.` then `[t=00:08] Charge: 18/20` | Capped at 20, then drain 2 |
| 7 s idle | `[t=00:15] Charge: 4/20` | 18 - 7x2 = 4 |
| `T 3` | `Error, charge level equal to or less than 0. Rover is offline!` then `[t=00:16] Charge: 0/20  -- ROVER OFFLINE --` | 4 - 9 <= 0, so offline |
| `R` | `Systems reset. Rover back online.` then `[t=00:17] Charge: 8/20` | Back to IBC; no drain this second |
| `Q` | `Telemetry link closed. Mission session ended.` | No further telemetry |

### Edge cases

- Enter at every prompt gives PDR 1, MBC 15, IBC 5.
- Landing exactly on MBC: normal confirmation, no cap error.
- Drain alone reaches 0: offline error with no command typed.
- Offline: C/S/D/T print `Rover is offline. Perform a reset (R) to continue.`; R and Q work; no drain.
- R restores the configured IBC, not 5.
- Unknown, lowercase, missing, zero, negative or extra arguments: both invalid lines, charge unchanged.
- `X` turns extras on and off; with extras off, `I` is invalid.
- Huge n does not overflow; the clock rolls from 00:59 to 01:00.
- Typing pauses mid-command: clock and drain keep going.
