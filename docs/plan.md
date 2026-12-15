# Plan

Marks, extras and who owns what. How the code works is in [`architecture.md`](architecture.md).

## Marks

| Criterion | Marks |
|---|---|
| Commands C, S, D, T, R, Q work correctly | 12 |
| Output matches the sample exactly | 1 |
| `disclaimer.txt` | 1 |
| Extra features | 6 |

## Extra features

| Feature | What it does |
|---|---|
| Mission Control gauge | Live colour-coded battery bar on the Bitmap Display, with a text fallback and percentage |
| Power forecast | Predicts time until the battery is empty from recent consumption |
| Rover status register | Rover state packed into one word; `I` command shows it; low-battery warning |
| Mission report | End-of-mission summary on Q: command counts, energy used, min/max charge, offline time |

## Roles

*Percentages are rough planning estimates of total hours, not IPAC scores.*

| Name | Owns | Extra | Percent |
|---|---|---|---|
| Herbie | `main`, `dispatch`, `tick`, the extras hooks, shared state and messages, integration | None | 18% |
| Ellie | Startup: `config_read`, `parse_positive`, `print_str`, `print_int` | Mission Control gauge | 18% |
| Jin | Keyboard, clock and telemetry: `event_loop`, `poll_keyboard`, `print_telemetry` | None | 16% |
| Luis | Parsing and charging: `parse_command`, `add_charge`, `do_recharge`, `do_solar`, `do_dock` | Power forecast | 16% |
| Chen | Drain, traverse and reset: `subtract_charge`, `do_traverse`, `do_reset` | Rover status register and audio alert | 16% |
| Victoria | Testing, `toggle_extras` (the `X` switch) and `disclaimer.txt` | Mission report | 16% |
