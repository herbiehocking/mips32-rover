# Plan

## Marks

| Criterion | Marks |
|---|---|
| Commands C, S, D, T, R, Q work correctly | 12 |
| Output matches the sample exactly | 1 |
| `disclaimer.txt` | 1 |
| Extra features | 6 |

## Extra Features

| Feature | What it does |
|---|---|
| Mission Control gauge | Live colour-coded battery bar on the Bitmap Display, with a text fallback and percentage |
| Power forecast | Predicts time until the battery is empty from recent consumption |
| Rover status register | Rover state packed into one word; `I` command shows it; low-battery warning |
| Mission report | End-of-mission summary on Q: command counts, energy used, min/max charge, offline time |

## Roles Overview

*Percentages are rough planning estimates of total hours (roughly 70 across the team), not IPAC scores.

| Name | Core | Extra | Percent |
|---|---|---|---|
| Herbie | Main program, dispatch, tick, Q, extras hooks, integration | None | 18% |
| Ellie | Startup configuration, number parser, print helpers | Mission Control gauge | 18% |
| Jin | Keyboard polling, clock, telemetry | None | 16% |
| Luis | Command parsing, charging (C, S, D) | Power forecast | 16% |
| Chen | Drain, traverse, reset | Rover status register | 16% |
| Victoria | Testing, extras switch, disclaimer | Mission report | 16% |

## Getting started

- **Herbie sets up a skeleton on day 1** (every procedure a stub), creates the GitHub Project, creates and assigns everyone's issues, and merges pull requests as they land.
- **Jin delivers a simple blocking version first** (syscall 8 input) so everyone can test early; MMIO polling replaces it later.
- **Victoria writes the expected transcripts from day 1** and checks every pull request against them.

## Roles

Procedure names below are defined in [`architecture.md`](architecture.md), along with the flow, shared state, procedures, register conventions, rules and expected behaviour.

### Herbie: Main program and integration (18%)

Owns `main`, `dispatch`, `tick`, `do_quit` and the extras hooks.

- Shared state, procedure contract and day-1 skeleton.
- `dispatch`: offline check first (only R and Q allowed), then branch on the letter; `X` goes to Victoria's `toggle_extras`; `I` goes to Chen only when extras are on. Prints the invalid-command and offline-rejection messages.
- `tick`, every second: elapsed + 1; drain PDR unless offline or reset this second; print telemetry; call `extras_after_tick`.
- Q: Victoria's report if extras are on, then the closing message.
- Merge into the single submission `.asm`.

---

### Ellie: Startup configuration (18%)

Owns `config_read`, `parse_positive`, `print_int`, `print_str`.

- Prompts for PDR, MBC, IBC; Enter gives 1, 15, 5 (read with syscall 8).
- Positive integers only; IBC > MBC asks for IBC again.
- Configuration summary printed exactly.
- `parse_positive` is shared with Luis and rejects overflow.

Extra, **Mission Control gauge** (`gauge_update`): battery bar on the Bitmap Display (base `0x10040000`), green to amber to red, redrawn every tick; text-bar fallback; percentage to one decimal place in fixed point.

---

### Luis: Command parsing and charging (16%)

Owns `parse_command`, `add_charge`, `do_recharge`, `do_solar`, `do_dock`.

- Parse a line such as `S 3` into a letter and n; R, Q, I and X stand alone. Invalid returns `$v0 = 0`; the parser never prints.
- `add_charge`: guards against overflow, caps at MBC, prints the cap error only when a request exceeds MBC.
- C n (+n), S n (+2n), D n (+2n), each confirming only on success.

Extra, **Power forecast** (`forecast_update`, `forecast_print`): exponential average of consumption per second (using `sra`); time-to-empty with `div`; shown in `I` and the Q report, plus a warning when a `T` would take the rover offline.

---

### Chen: Drain, traverse and reset (16%)

Owns `subtract_charge`, `do_traverse`, `do_reset`.

- `subtract_charge`: used by T and the drain; clamps at 0; on newly reaching 0 sets offline, prints the offline error, returns 1.
- T n (-3n): compare n with the charge before multiplying, so a huge n cannot overflow.
- R, online or offline: load IBC with `lw`, set `reset_skip`, print the reset message.

Extra, **Rover status register** (`flags_update`, `do_info`): state flags packed into one word with masks and shifts; low-battery flag below 25% of MBC with a one-off warning; `I` prints the word in binary, decoded, then Luis's forecast.

Also: audio alert (syscall 31) when the low-battery or offline flag turns on.

---

### Jin: Keyboard, clock and display (16%)

Owns `event_loop`, `poll_keyboard`, `print_telemetry`.

- Blocking version first, then MMIO polling: buffer characters until Enter, then pass the line to Luis and Herbie.
- Prompt and echo in the Run I/O console (syscall 11); reprint the prompt and typed text after each telemetry line.
- Syscall 30 clock: call `tick` once per elapsed second, catching up on any missed.
- `print_telemetry`: `[t=mm:ss] Charge: x/MBC`, zero-padded, plus the offline marker.

---

### Victoria: Testing, extras switch and disclaimer (16%)

Owns testing, `extras_on`, `disclaimer.txt`.

- Expected transcripts from day 1; run them after every merge; report mismatches as issues.
- Check every message against the brief, character for character.
- `toggle_extras` for the `X` command; extras start off.
- `disclaimer.txt` (each extra, and that `X` turns them on); make sure everyone submits IPAC.

Extra, **Mission report** (`record_event`, `report_update`, `report_print`): counters in one array indexed by command; energy gained and spent, min/max charge, seconds offline; printed on Q before the closing message, with Luis's forecast.
