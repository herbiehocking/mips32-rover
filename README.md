# Planetary Rover Power Controller

COMP0068 group coursework (20% of the module). A MIPS32 program for the MARS simulator that manages a planetary rover's battery: the charge drains every second, and the operator can recharge, align the solar panels, dock, traverse, reset or quit.

The full brief and the IPAC peer-assessment guide are on Moodle.

## HTML Link

https://mips32plan.onrender.com

## Task Allocation

The core requirements are divided into six groups, one per team member.

| Person | Group | Responsibilities |
|---|---|---|
| 1 | Startup and configuration | Ask for power drain rate, maximum battery capacity and initial battery charge. Accept Enter for defaults of 1, 15 and 5 respectively. Initialise the rover. |
| 2 | Input and validation | Read commands, recognise uppercase command letters and extract numerical arguments. Reject unknown commands, missing arguments and non-positive or invalid numbers. Input collection must allow the simulation clock to keep progressing. |
| 3 | Command interpretation | Translate C n into +n, S n and D n into +2n, and T n into -3n. Recognise reset and quit requests. Preserve the distinction between solar align and dock for their confirmation messages. |
| 4 | Battery rules and rover state | Apply requested changes, clamp charge between zero and maximum capacity, and identify the required success or error result. Handle offline transitions, allow only reset or quit while offline, and restore the configured initial charge on reset. |
| 5 | Time and main loop | Track elapsed time, apply natural drain every simulated second and coordinate the other parts. Apply commands before that second's drain. Suspend drain while offline and resume it on the second following reset. Handle program termination. |
| 6 | Display and messages | Print the required startup prompts, configuration summary, command prompts, confirmations, errors, timestamps, charge levels, offline indicator and quit message exactly as specified in the brief. |

### Working Independently

Each member can develop and test their part using temporary example values.

Before writing substantial assembly, agree on how the parts exchange configuration, commands, battery state and result information. Combine small working parts regularly rather than leaving integration until the end.

Each member is responsible for testing their own part and helping with integration. The battery rules and main loop are heavier tasks and may need support from other members.

## Extra Features

**Extra features: TBD.** The team will decide on extra features together. They are excluded from the current task allocation and can involve all members.

## Submission

- One `.asm` file, uploaded through the Moodle link.
- `disclaimer.txt`: whether and how GenAI was used, and which extra features we added.
- Each member submits their own IPAC form on Moodle.

## Running

Open the `.asm` file in [MARS](https://computerscience.missouristate.edu/mars-mips-simulator.htm), assemble and run.

## Rules

- This repo is private. Do not copy code from former students or online sources.
- GenAI is allowed in an assistive role only (UCL Category 2) and must be declared in `disclaimer.txt`.
