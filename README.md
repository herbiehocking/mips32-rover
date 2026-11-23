# Planetary Rover Power Controller in MIPS32

A Planetary Rover Power Controller in MIPS32 for the MARS simulator. The rover's battery drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

## Docs

- [`docs/PLAN.md`](docs/PLAN.md): marks, extras and roles
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): program flow, shared state, decisions, expected behaviour (tests), procedure contract, extras hooks and register conventions
- [`docs/CODING_GUIDE.md`](docs/CODING_GUIDE.md): MARS setup and MIPS starter code for each role

Tasks and progress are tracked on the **mips32-rover** GitHub Project (repo › Projects tab).

## Running

1. Open the `.asm` file in [MARS](https://computerscience.missouristate.edu/mars-mips-simulator.htm).
2. **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS.**
3. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard.

## Contributing

1. Your issues are already created and assigned to you: open the project board and check **My items**.
2. Pull `main`, then make a branch for the issue: `git switch -c 7-subtract-charge`.
3. Commit small and often.
4. Open a pull request with `Closes #7` in the description. Someone else tests it in MARS before it is merged.
5. Never commit directly to `main`.

## Submission

- One `.asm` file, uploaded through the Moodle link (no email).
- `disclaimer.txt` (contents to be agreed).
- Each member submits their own IPAC form on Moodle.

## Rules

- This repo is private. Do not copy code from former students or online sources.
- Only claim work, features and tests the team actually did.
