# Planetary Rover Power Controller in MIPS32

A Planetary Rover Power Controller in MIPS32 for the MARS simulator. The rover's battery drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

- Tasks and progress are tracked on the [MIPS32 Rover project board](https://github.com/users/herbiehocking/projects/1)

## Docs

[`docs/plan.md`](docs/plan.md): marks, extras and roles

[`docs/architecture.md`](docs/architecture.md): how it works, procedures, conventions, rules and tests


## Running

1. [Download MARS 4.5](https://github.com/dpetersanderson/MARS/releases/tag/v.4.5.1) (`Mars4_5.jar`, Java required) and open any file in `src/`.
2. In **Settings**, turn **on** Assemble all files in directory, Initialize Program Counter to global 'main' if defined, and Permit extended (pseudo) instructions and formats. Turn **off** Delayed branching and Popup dialog for input syscalls. Leave Memory Configuration on Default.
3. **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS.**
4. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard .
5. Type `X` to switch the extra features on or off.

## Building merged.asm

`merged.asm` is the whole program in one file. It is generated from `src/` by `tools/build.py`, so never edit it by hand: change the modules in `src/`, then rebuild it.

```sh
python3 tools/build.py           # write merged.asm
python3 tools/build.py --check   # check merged.asm matches src/
```

To run it, open `merged.asm` in MARS, then follow steps 3 to 5 above. `main` comes first in the file, so it starts at `main` even without **Initialize Program Counter to global 'main' if defined**.

## Checks

Every pull request runs three automatic checks: `merged.asm` matches `src/`, everything assembles in MARS, and the brief's sample scenario matches exactly. To run the sample test locally:

```sh
python3 tests/sample_test.py path/to/Mars4_5.jar
```

## Contributing

1. GitHub issues are assigned to each member: open the project board and check **My items**.
2. Pull `main`, then make a branch for the issue: e.g. `git switch -c 7-subtract-charge`.
4. If you changed `src/`, run `python3 tools/build.py` and commit the updated `merged.asm` too.
5. Open a pull request with `Closes #7` in the description. Someone else tests it in MARS before it is merged.
6. Never commit directly to `main`.

## Submission

- `merged.asm`, uploaded through the Moodle link.
- `disclaimer.txt`: GenAI use and the extra features.
- Each member submits their own IPAC form on Moodle.
