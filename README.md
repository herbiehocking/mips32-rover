# Planetary Rover Power Controller in MIPS32

A Planetary Rover Power Controller in MIPS32 for the MARS simulator. The rover's battery drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

## Docs

- [`docs/plan.md`](docs/plan.md): marks, extras and roles
- [`docs/architecture.md`](docs/architecture.md): how it works, procedures and register conventions, rules and expected behaviour (tests)
- [`docs/coding-guide.md`](docs/coding-guide.md): MARS setup and MIPS starter code for each role

Tasks and progress are tracked on the **MIPS32 Rover** GitHub Project (repo › Projects tab).

## Running

1. Open any file in `src/` in [MARS 4.5](https://github.com/dpetersanderson/MARS/releases/tag/v.4.5.1), with **Settings › Assemble all files in directory** and **Settings › Initialize Program Counter to global 'main' if defined** ticked.
2. **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS.**
3. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard (typing in the wrong window looks like the program is ignoring you).
4. Type `X` to switch the extra features on or off.

### `merged.asm`

`merged.asm` is the whole program in one file. It is generated from `src/` by `tools/build.py`, so never edit it by hand: change the modules in `src/`, then rebuild it.

```
python3 tools/build.py                   # write merged.asm
python3 tools/build.py --check    # check merged.asm matches src/
```

To run it, open `merged.asm` in MARS, then follow steps 2 to 4 above. `main` comes first in the file, so it starts at `main` even without ***Initialize Program Counter to global 'main' if defined***.

## Contributing

1. Github issues are assigned to each member: open the project board and check **My items**.
2. Pull `main`, then make a branch for the issue: e.g. `git switch -c 7-subtract-charge`.
3. Commit small and often.
4. If you changed `src/`, run `python3 tools/build.py` and commit the updated `merged.asm` too.
5. Open a pull request with `Closes #7` in the description. Someone else tests it in MARS before it is merged.
6. Never commit directly to `main`.

## Submission

- `merged.asm`, uploaded through the Moodle link (no email).
- `disclaimer.txt` (contents to be agreed).
- Each member submits their own IPAC form on Moodle.
