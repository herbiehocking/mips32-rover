# Planetary Rover Power Controller

COMP0068 group coursework (20% of the module). A MIPS32 program for the MARS simulator that manages a planetary rover's battery: the charge drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

The full brief and the IPAC peer-assessment guide are on Moodle.

## Team plan

Interactive plan (roles, schedule, architecture, test plan, checklist): https://mips32plan.onrender.com

Source: [`docs/plan.html`](docs/plan.html). Names and ticks entered on the page are saved only in your own browser, so the table below is the record of who owns what.

## Roles

| Member | Role | Owns | Responsibilities | Effort | Name |
|---|---|---|---|---|---|
| A | Architecture and integration lead | `main`, `dispatch`, `do_quit`, data section | Shared state, procedure contract and Git workflow. Main loop. Dispatch, including the offline gate (only R and Q accepted while offline). Q prints the quit message and exits. Every user-facing string lives in one `.data` section. Merges all modules into the single `.asm`. | 17% | TBC |
| B | Startup, configuration and helpers | `config_read`, `parse_positive`, `print_str`, `print_int` | Banner, PDR/MBC/IBC prompts and configuration summary. Blank Enter gives defaults 1, 15, 5 (read a string, not syscall 5, which errors on an empty line). Shared `parse_positive` used by configuration and commands. Handles invalid configuration input once agreed. | 15% | TBC |
| C | Command parsing and charging | `parse_command`, `do_recharge`, `do_solar`, `do_dock` | Parses an uppercase letter and positive n from the command buffer. Unknown letter, missing n or n <= 0 prints the invalid-command message. C n (+n), S n (+2n) and D n (+2n) through `apply_change`, with distinct confirmations printed only on success. | 16% | TBC |
| D | Battery rules, traverse and reset | `apply_change`, `do_traverse`, `do_reset` | `apply_change` is the only place that changes the charge: clamps to 0..MBC, prints the capping error only when a request exceeds MBC (landing exactly on MBC is a success), and takes the rover offline at 0. T n (-3n). R restores the configured IBC and skips that second's drain. | 17% | TBC |
| E | Timer, input polling and telemetry | `poll_input`, `check_clock`, `drain`, `print_telemetry` | Non-blocking keyboard input (MARS Keyboard and Display MMIO) into `command_buffer`, so the clock keeps running while the operator is idle. One-second tick: command first, then drain PDR via `apply_change`. No drain while offline or on the reset tick. Prints `[t=mm:ss] Charge: x/MBC`, zero-padded, plus `  -- ROVER OFFLINE --` when offline. | 18% | TBC |
| F | Verification and extras lead | Test plan, extras switch, `disclaimer.txt` | Runs the sample scenario and boundary tests in MARS after every merge. Checks every message against the brief character for character. Leads the extras with whoever is free. Keeps the GenAI log and writes `disclaimer.txt`. | 17% | TBC |

Review pairs: A and D, B and C, E and F. Everyone writes MIPS, can explain their own code, and reviews their partner's pull requests.

## Decisions to agree at kickoff

1. **When telemetry prints.** Printing every second would add lines such as `[t=00:01]` that the sample does not show; the sample prints after each command and after idle stretches. Agree a rule, or ask on the Moodle forum, before E builds it.
2. **Invalid configuration.** What happens if someone enters 0, text, or an IBC above MBC (reprompt or clamp). It must not change the sample run.
3. **Invalid-command message.** Whether `n should be positive` is printed for every invalid command or only when n <= 0 (ask on the forum).
4. **Deadline.** Not stated in the brief. Put real dates on the schedule once confirmed.
5. **Extras.** Choose two or three (see below).

## Architecture

```
BOOT
  Read PDR, MBC, IBC (Enter gives 1, 15, 5); charge = IBC; offline = 0
  MAIN LOOP
    poll_input: if a full line is ready
      parse_command, then dispatch
        offline and not R or Q  -> "Rover is offline..." message
        C n / S n / D n / T n   -> apply_change(+n / +2n / +2n / -3n)
        R                       -> charge = IBC, online, skip this tick's drain
        Q                       -> quit message, exit
        invalid                 -> invalid-command message, charge unchanged
    check_clock: on each new second
      drain PDR via apply_change (skipped when offline or on the reset tick)
      print_telemetry (per the agreed rule)
```

### Shared state

All in one `.data` section owned by A: `charge`, `pdr`, `mbc`, `ibc`, `elapsed`, `offline`, `reset_skip`, `command_buffer`, `extras_on`, and every message string.

### Procedure contract

| Procedure | Owner | In | Out |
|---|---|---|---|
| `poll_input` | E | | `$v0` = 1 when Enter has been pressed and a line is in `command_buffer`, else 0 |
| `parse_command` | C | `$a0` = line address | `$v0` = letter, or 0 if invalid; `$v1` = n (0 for R and Q) |
| `parse_positive` | B | `$a0` = text address | `$v0` = positive integer, or 0 if not valid |
| `apply_change` | D | `$a0` = signed change | `$v0` = 0 success, 1 capped, 2 offline (prints the error itself) |
| `dispatch` | A | `$a0` = letter, `$a1` = n | `$v0` = 1 if the operator quit |

Command handlers print their confirmation only when `apply_change` returns 0. In the sample, `C 30` prints just the capping error.

### Conventions

- Arguments in `$a0` to `$a3`, results in `$v0` and `$v1`.
- `$t0` to `$t9` can be overwritten by any call. A procedure that changes `$s0` to `$s7`, or calls another procedure, saves them and `$ra` on the stack first.
- Labels are global once merged, so prefix internal labels with the procedure name (`apply_change_capped:`).
- Never reword the required messages.

## Development setup

- Each module lives in its own file under `src/`. Shared labels are marked `.globl`.
- In MARS, tick **Settings > Assemble all files in directory** and **Initialize Program Counter to global 'main' if defined**.
- Input polling needs **Tools > Keyboard and Display MMIO Simulator > Connect to MIPS**.
- A combines the modules into the single submission `.asm` and tests it on its own in MARS.

## Git workflow

1. Pull `main` before starting work.
2. One branch per task: `git switch -c parse-command`.
3. Commit small and often with clear messages.
4. Push and open a pull request. Your review partner tests it in MARS before it is merged.
5. Never commit directly to `main`.

## Schedule

Suggested 10 working days. Add real dates once the deadline is confirmed.

| Days | Stage | Done when |
|---|---|---|
| 1 to 2 | Design: MARS set up, contract and decisions agreed | Everyone can run a skeleton in MARS |
| 3 to 5 | Parallel implementation on branches; extras started | Each module works with test values and is reviewed |
| 6 to 8 | Integration and scenario testing | Merged build reproduces the sample and passes edge cases |
| 9 to 10 | Audit and submission | Extras off reproduces the sample exactly; deliverables and IPAC forms checked |

## Testing

The sample scenario (PDR 2, MBC 20, IBC 8) must reproduce exactly: `[t=00:03] 2/20`, then after C 6, S 3, D 2, T 2 and C 30: 6, 10, 12, 4, 18; after 7 idle seconds 4; T 3 goes offline at 0; R gives 8; Q ends the session. Full matrix and boundary tests are in the plan. Only mark a test passed after running it in MARS.

## Extra features (6 marks)

Every extra sits behind a startup switch that is off by default, so the core output still matches the sample exactly. Aim for two or three polished features. Candidates:

- Live battery gauge on the MARS Bitmap Display (or a text bar)
- Status flags packed into one word with bitwise operations, plus an info command
- Mission log and end-of-mission summary on Q
- Low-battery warning below 25% of MBC
- Audio alerts with the MARS MIDI syscalls

## Submission

- One `.asm` file, uploaded through the Moodle link.
- `disclaimer.txt`: whether and how GenAI was used, and which extra features we added.
- Each member submits their own IPAC form on Moodle. Missing forms delay everyone's marks.

## GenAI log

UCL Category 2: assistive use only, declared in `disclaimer.txt`. Add a row whenever you use an AI tool.

| Date | Who | Tool | What for |
|---|---|---|---|
| 2026-11-23 | Herbie | Claude | Revised README and team plan page (roles, contract, schedule); no project code |

## Rules

- This repo is private. Do not copy code from former students or online sources.
- Only claim work, features and tests the team actually did.
