# Planetary Rover Power Controller in MIPS32

A Planetary Rover Power Controller in MIPS32 for the MARS simulator. The rover's battery drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

## Docs

- [`docs/plan.md`](docs/plan.md): marks, extras and roles
- [`docs/architecture.md`](docs/architecture.md): how it works, procedures and register conventions, rules and expected behaviour (tests)
- [`docs/coding-guide.md`](docs/coding-guide.md): MARS setup and MIPS starter code for each role

Tasks and progress are tracked on the **MIPS32 Rover** GitHub Project (repo › Projects tab).

## Running

1. Open any file in `src/` in [MARS](https://computerscience.missouristate.edu/mars-mips-simulator.htm), with **Settings › Assemble all files in directory** and **Settings › Initialize Program Counter to global 'main' if defined** ticked.
2. **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS.**
3. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard.
4. Type `X` to switch the extra features on or off.

### `merged.asm`

`merged.asm` in the project root is the same program in one file. Open that file, not a file in `src/`, and do not move it into `src/` or the pieces will be assembled twice.

1. In **Settings**, tick **Initialize Program Counter to global 'main' if defined** and **Permit extended (pseudo) instructions**. Untick **Delayed branching** and **Popup dialog for input syscalls**. **Assemble all files in directory** can stay ticked: `merged.asm` is outside `src/`.
2. **File › Open** `merged.asm`, then **Run › Assemble** and **Run › Go**.
3. **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS.**
4. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard. Type `X` to switch the extra features on or off.

## Contributing

1. Github issues are assigned to each member: open the project board and check **My items**.
2. Pull `main`, then make a branch for the issue: e.g. `git switch -c 7-subtract-charge`.
3. Commit small and often.
4. Open a pull request with `Closes #7` in the description. Someone else tests it in MARS before it is merged.
5. Never commit directly to `main`.

## Submission

- One `.asm` file, uploaded through the Moodle link (no email).
- `disclaimer.txt` (contents to be agreed).
- Each member submits their own IPAC form on Moodle.
