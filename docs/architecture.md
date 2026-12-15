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
      offline and not R or Q -> offline rejection message (even for invalid input)
      C n -> add_charge(n)       S n, D n -> add_charge(2n)
      T n -> subtract_charge(3n)
      R   -> charge = IBC; reset_skip = 1
      Q   -> report_print if extras on; closing message; exit
      I   -> do_info if extras on, otherwise invalid
      X   -> toggle_extras (Victoria)
      invalid -> both invalid lines
      command ran -> record_event (counts only when extras are on)
    a second has passed -> tick (Herbie)
      elapsed + 1
      online and not reset_skip -> subtract_charge(PDR)
      reset_skip = 0
      print_telemetry (Jin)
      extras_after_tick
      event_loop_prompt (Jin): reprint the prompt and typed text
```

### Shared state

Defined once in `.data` and used across everyone's code. The charge only changes through `add_charge` and `subtract_charge`.

| Variable | Holds |
|---|---|
| `charge` | Current battery charge, always 0 to MBC |
| `IBC` | Initial battery charge from startup (restored by R) |
| `PDR` | Power drain rate: charge lost each second |
| `MBC` | Maximum battery capacity |
| `elapsed` | Seconds since telemetry began (for `[t=mm:ss]`) |
| `offline` | 1 when the rover is offline, else 0 |
| `reset_skip` | 1 if R was used this second, so that second's drain is skipped |
| `command_buffer` | The typed line, null-terminated, no newline |
| `extras_on` | 1 when extras are switched on with `X`, else 0 |

Three more are shared between modules but defined by the module that owns them:

| Variable | Defined in | Holds |
|---|---|---|
| `extra_drain` | `drain.asm` | Charge a traverse removed this second, added into the forecast; `tick` clears it |
| `last_letter` | `status.asm` | The latest command that ran, so the docked and solar flags survive later ticks |
| `event_loop_bol` | `loop.asm` | 1 when the console cursor is at the start of a line |

## Code interface

### Procedures

Extras hooks return at once when `extras_on` is 0.

| Procedure | Owner | In | Out / effect |
|---|---|---|---|
| `config_read` | Ellie | | PDR, MBC, IBC stored; summary printed |
| `parse_positive` | Ellie | `$a0` = text | `$v0` = positive integer, or 0 |
| `print_str` / `print_int` | Ellie | `$a0` = string address / integer | Prints it |
| `parse_command` | Luis | `$a0` = line | `$v0` = letter or 0; `$v1` = n |
| `add_charge` | Luis | `$a0` = amount | `$v0` = 1 if capped (prints cap error) |
| `subtract_charge` | Chen | `$a0` = amount | `$v0` = 1 if newly offline (prints offline error) |
| `do_recharge` / `do_solar` / `do_dock` | Luis | `$a0` = n | `$v0` = 1 when the command ran (a capped charge still counts); confirmation only if not capped |
| `do_traverse` / `do_reset` | Chen | `$a0` = n (T only) | `$v0` = 1 when the command ran (going offline still counts); confirmation only if still online; with extras on, T warns first if it will empty the battery |
| `dispatch` | Herbie | `$a0` = letter, `$a1` = n | `$v0` = 1 if quit |
| `tick` | Herbie | | One second: drain, telemetry, extras, then the prompt |
| `event_loop` / `print_telemetry` | Jin | | Polls keyboard and clock; prints telemetry |
| `event_loop_prompt` | Jin | | From `tick` and the keyboard: prints the prompt and anything typed |
| `toggle_extras` | Victoria | | Flips `extras_on`; prints `Extras enabled.` or `Extras disabled.` |
| `record_event` | Herbie (Victoria, Chen) | `$a0` = letter, `$a1` = change | Extras hook, from `dispatch` after a command that ran: `report_command`, `flags_update` |
| `extras_after_tick` | Herbie (Ellie, Luis, Chen, Victoria) | `$a0` = drain this second | Extras hook, from `tick`: `gauge_update`, `forecast_update`, `flags_update`, `report_update` |
| `do_info` | Chen (Luis) | | Extras hook, from `dispatch` on `I`: status output, then `forecast_print` |
| `report_print` | Victoria (Luis) | | Extras hook, from `dispatch` on `Q`: mission report with the forecast |
| `gauge_update` | Ellie | | Extra, from `extras_after_tick`: redraws the gauge |
| `forecast_update` | Luis | `$a0` = drain this second | Extra, from `extras_after_tick`: updates the average |
| `forecast_print` | Luis | | Extra, from `do_info` and `report_print`: prints time to empty |
| `flags_update` | Chen | | Extra, from the hooks: updates the status flags and low-battery warning |
| `report_update` | Victoria | `$a0` = drain this second | Extra, from `extras_after_tick`: updates min/max and offline time |
| `report_command` | Victoria | `$a0` = letter, `$a1` = change | Extra, from `record_event`: counts the command and the energy it moved |
| `report_span` | Victoria | | Extra, from `toggle_extras` and the report: samples the lowest and highest charge |
| `forecast_reset` | Luis | | Extra, from `do_reset`: starts the average again |

Only procedures called by someone else are listed; internal helpers (such as `poll_keyboard`) are up to their owner.

### Messages

Every required message lives in `data.asm` under these labels, copied exactly from the brief; the extras' own text lives in their modules. Never retype a message: load its label. Complete lines end with `\n` in the `.asciiz`; parts that continue on the same line do not.

| Label | Exact text | Printed by |
|---|---|---|
| `msg_banner` | `=== ROVER POWER CONTROLLER v1.0 ===` | Ellie |
| `msg_ask_pdr` | `Enter power drain rate PDR (units/sec) [default 1]: ` (ends with a space) | Ellie |
| `msg_ask_mbc` | `Enter maximum battery capacity MBC [default 15]: ` (ends with a space) | Ellie |
| `msg_ask_ibc` | `Enter initial battery charge IBC [default 5]: ` (ends with a space) | Ellie |
| `msg_cfg_pdr` | `Configuration accepted. PDR = ` (after a blank line) | Ellie |
| `msg_cfg_mbc` | `, MBC = ` | Ellie |
| `msg_cfg_ibc` | `, IBC = ` | Ellie |
| `msg_online` | `Rover online. Beginning telemetry.` | Ellie |
| `msg_prompt` | `Command (C n \| S n \| D n \| T n \| R \| Q): ` (ends with a space) | Jin |
| `msg_t_open` | `[t=` | Jin |
| `msg_colon` | `:` | Jin |
| `msg_t_charge` | `] Charge: ` | Jin |
| `msg_slash` | `/` | Jin |
| `msg_offline_tag` | `  -- ROVER OFFLINE --` (two leading spaces) | Jin |
| `msg_recharge` | `Recharge accepted: +` | Luis |
| `msg_solar` | `Solar array aligned: +` | Luis |
| `msg_dock` | `Docked at charging station: +` | Luis |
| `msg_traverse` | `Traverse executed: -` | Chen |
| `msg_units` | ` units.` (starts with a space; follows n in every confirmation) | Luis, Chen |
| `msg_err_cap` | `Error, maximum battery capacity reached! Capped to the Max.` | Luis |
| `msg_err_offline` | `Error, charge level equal to or less than 0. Rover is offline!` | Chen |
| `msg_err_rejected` | `Rover is offline. Perform a reset (R) to continue.` | Herbie |
| `msg_err_invalid` | `Invalid command. Use C n \| S n \| D n \| T n \| R \| Q.` then a new line, then `n should be positive` | Herbie |
| `msg_reset` | `Systems reset. Rover back online.` | Chen |
| `msg_quit` | `Telemetry link closed. Mission session ended.` | Herbie |
| `msg_extras_on` | `Extras enabled.` | Victoria |
| `msg_extras_off` | `Extras disabled.` | Victoria |

### Conventions

- Each module lives in its own file under `src/`. Any label another file uses must be declared with `.globl`, including `main` and the shared state. `tools/build.py` combines the modules into `merged.asm`.
- Arguments in `$a0` to `$a3`, results in `$v0` and `$v1`; `$t` registers can be overwritten by any call.
- A procedure that calls another saves `$ra` and `$fp`, sets the frame pointer, and saves any `$s` it changes (Lecture 9):

```mips
my_procedure:
    addiu $sp, $sp, -12     # frame: $ra, $fp, $s0
    sw    $ra, 8($sp)
    sw    $fp, 4($sp)
    sw    $s0, 0($sp)       # saved because the body uses $s0
    addiu $fp, $sp, 8       # $fp marks the top of this frame

    # ... body, including jal other_procedure ...

    lw    $s0, 0($sp)       # restore in reverse
    lw    $fp, 4($sp)
    lw    $ra, 8($sp)
    addiu $sp, $sp, 12
    jr    $ra
```

- Prefix internal labels with the procedure name (`add_charge_capped:`).
- Never reword the required messages.

### Useful syscalls

Put the number in `$v0`, the arguments in `$a0` to `$a3`, then `syscall`.

| `$v0` | Does | Arguments / result |
|---|---|---|
| 1 | Print integer | `$a0` = integer |
| 4 | Print string | `$a0` = address of a null-terminated string |
| 8 | Read string | `$a0` = buffer, `$a1` = length (blocks until Enter; adds a newline) |
| 10 | Exit | |
| 11 | Print character | `$a0` = character |
| 30 | System time | `$a0` = low word, `$a1` = high word, in milliseconds |
| 31 | Play a MIDI tone | `$a0` = pitch, `$a1` = duration (ms), `$a2` = instrument, `$a3` = volume |
| 35 | Print integer in binary | `$a0` = integer |

## Behaviour

### Mission report (extra)

Printed on `Q` before the closing line, only when extras are on. Nothing is counted while extras are off, and turning them off does not clear the counts.

- **Commands:** each C, S, D, T and R that ran, including a capped charge and a traverse that goes offline. Invalid and rejected commands are not counted.
- **Energy gained:** charge actually added by C, S and D.
- **Energy spent:** charge actually removed by T, plus the drain each second.
- **Lowest / highest charge:** sampled when `X` turns extras on, after every command and every second.
- **Seconds offline:** seconds spent offline while extras are on.
- Ends with the power forecast.

### Sample scenario (PDR 2, MBC 20, IBC 8, extras off)

Telemetry also prints for the seconds in between; these lines must match exactly.
Checked automatically on every pull request (`tests/sample_test.py`).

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

### Rules and edge cases

- Telemetry prints every second; after each line, the prompt and anything already typed are printed again.
- IBC > MBC asks for IBC again and keeps the first two values.
- The offline marker has two spaces: `0/20  -- ROVER OFFLINE --`.
- Enter at every prompt gives PDR 1, MBC 15, IBC 5.
- Landing exactly on MBC: normal confirmation, no cap error.
- Drain alone reaches 0: offline error with no command typed.
- Offline: anything but R and Q (including invalid input, `I` and `X`) prints `Rover is offline. Perform a reset (R) to continue.`; no drain.
- R restores the configured IBC, not 5.
- Unknown, lowercase, missing, zero, negative or extra arguments: both invalid lines, charge unchanged.
- Extras are off by default. `X` turns them on and off, printing `Extras enabled.` or `Extras disabled.`; with extras off, `I` is invalid and `Q` prints no mission report.
- n too large for 32 bits is invalid; a large valid n caps the charge (C, S, D) or takes the rover offline (T) without overflowing. The clock rolls from 00:59 to 01:00.
- Typing pauses mid-command: clock and drain keep going.
- Typing before the first second: the prompt appears with the first key.
