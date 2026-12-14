# Coding guide

Starter material for each role. The snippets are teaching examples with TODOs, not finished code: complete them yourself and test in MARS. Roles are in [`plan.md`](plan.md); procedures, rules and expected output are in [`architecture.md`](architecture.md).

## Before you start

### MARS setup

1. [Download MARS 4.5](https://github.com/dpetersanderson/MARS/releases/tag/v.4.5.1) (`Mars4_5.jar`) and open it (Java required).
2. In the **Settings** menu (MARS remembers these):
   - **On:** Assemble all files in directory; Initialize Program Counter to global 'main' if defined; Permit extended (pseudo) instructions and formats.
   - **Off:** Delayed branching; Popup dialog for input syscalls.
   - **Memory Configuration:** leave on Default (`.data` at `0x10010000`, Bitmap Display at `0x10040000`).
3. Open `src/main.asm`, then **Run › Assemble** and **Run › Go**. Until the stubs are filled in, it just prints `-- program is finished running --`.
4. For input polling: **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS**.
5. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard. Type `X` to switch the extras on or off.
6. Check every timestamp, charge level and exact English message.

### Working across several files

- Each module lives in its own file under `src/`.
- Any label another file uses must be declared with `.globl` (for example `.globl subtract_charge`), including `main` and the shared state.
- Herbie combines everything into the single submission `.asm` and tests it on its own.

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
| 34 | Print integer in hex | `$a0` = integer |
| 35 | Print integer in binary | `$a0` = integer |

### Calling other procedures

`jal` overwrites `$ra`, so any procedure that calls another one must save `$ra` first (lecture 9). Save any `$s` registers you use in the same way.

```mips
my_procedure:
    addi $sp, $sp, -8      # make room for two words
    sw   $ra, 4($sp)       # save the return address
    sw   $s0, 0($sp)       # save $s0 because we use it below

    # ... body, including jal other_procedure ...

    lw   $s0, 0($sp)       # restore in reverse
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra
```

## Core starter code

### Herbie: Shared state, dispatcher, tick

The real versions are in `src/data.asm` and `src/main.asm`; this is the shape.

```mips
# Herbie: shared variables (agree these names first)
.data
.globl charge, IBC, PDR, MBC, elapsed
.globl offline, reset_skip, command_buffer, extras_on
charge:         .word 0
IBC:            .word 5
PDR:            .word 1
MBC:            .word 15
elapsed:        .word 0
offline:        .word 0
reset_skip:     .word 0
extras_on:      .word 0
command_buffer: .space 64     # typed line, null-terminated, no newline

.text
.globl main
main:
    jal config_read        # Ellie fills PDR/MBC/IBC
    lw  $t0, IBC
    sw  $t0, charge
    jal event_loop         # Jin's loop, returns after Q
    li  $v0, 10            # exit
    syscall

# Jin's loop calls this when a complete line arrives
# $a0 = command ASCII, $a1 = positive argument
dispatch:
    # TODO: save $ra (this procedure calls jal)
    # TODO: reject everything except R and Q when offline
    # TODO: branch to C/S/D/T/R/Q; X -> toggle_extras; I -> do_info only when extras_on
    # TODO: on success, jal record_event
    jr  $ra

# Jin's loop calls this once per elapsed second
tick:
    # TODO: save $ra
    # TODO: elapsed + 1
    # TODO: if online and reset_skip == 0: jal subtract_charge ($a0 = PDR)
    # TODO: reset_skip = 0, then jal print_telemetry
    # TODO: jal extras_after_tick
    jr  $ra
```

`.word` stores an integer in memory; `lw` loads, `sw` stores, `jal` calls and `jr $ra` returns.

### Ellie: Defaults and validation

```mips
# Example: detect an empty input line after syscall 8
.data
input_buf: .space 64
.text
read_one_line:
    li  $v0, 8
    la  $a0, input_buf
    li  $a1, 64
    syscall
    lb  $t0, input_buf
    li  $t1, 10           # ASCII newline ('\n')
    beq $t0, $t1, read_one_line_default
    # TODO: save $ra, then jal parse_positive with $a0 = buffer
    jr  $ra
read_one_line_default:
    # TODO: choose default 1, 15 or 5
    jr  $ra
```

`syscall 8` reads a whole line into the buffer, and `lb` loads its first byte. A blank line is just a newline. Reject numbers that overflow.

### Luis: Parse a command

```mips
# $a0 -> command_buffer: the typed line, null-terminated, no newline
parse_command:
    lb  $t0, 0($a0)
    li  $t1, 83          # ASCII 'S'
    beq $t0, $t1, parse_command_s
    # TODO: C D T R Q I X, and invalid input
    move $v0, $zero      # 0 = invalid
    jr  $ra
parse_command_s:
    # TODO: validate EXACTLY one positive integer
    # TODO: call parse_positive, return n in $v1
    li  $v0, 83
    jr  $ra
```

83 is the ASCII code for uppercase S. Real parsing must check the rest of the line: the separator, the end of the string and extra arguments. R, Q, I and X stand alone. `add_charge` should also guard against 2n overflowing.

### Chen: Reusable subtraction

```mips
# Input:  $a0 = amount to subtract (nonnegative)
# Output: $v0 = 1 only when this call reaches zero
subtract_charge:
    lw   $t0, charge
    move $v0, $zero
    beq  $t0, $zero, subtract_charge_done
    sltu $t1, $t0, $a0   # charge < amount (unsigned)
    bne  $t1, $zero, subtract_charge_zero
    beq  $t0, $a0, subtract_charge_zero
    subu $t0, $t0, $a0
    sw   $t0, charge
    jr   $ra
subtract_charge_zero:
    sw   $zero, charge
    # TODO: set offline = 1 and print the offline error
    li   $v0, 1
subtract_charge_done:
    jr   $ra
```

This assumes a validated nonnegative amount. `sltu` compares safely, so the charge never goes negative. Handle 3n overflow in `do_traverse` by comparing n with the remaining charge first.

### Jin: Nonblocking keyboard polling

```mips
# MARS Keyboard and Display MMIO receiver
# 0xFFFF0000 = control (bit 0 = key ready); 0xFFFF0004 = data
poll_keyboard:
    li   $t0, 0xFFFF0000
    lw   $t1, 0($t0)
    andi $t1, $t1, 1
    beq  $t1, $zero, poll_keyboard_none
    lw   $t2, 4($t0)      # low byte: received char
    andi $t2, $t2, 255
    # TODO: echo with syscall 11
    # TODO: on Enter, end command_buffer with a 0 byte (no newline); otherwise store the character
poll_keyboard_none:
    jr   $ra

# Time: syscall 30 returns milliseconds (low word in $a0, high in $a1)
# TODO: compare with next_tick; call tick once per missed second
# TODO: after each telemetry line, reprint the prompt and the typed text
```

Do not use blocking `syscall 8` in the main loop, or the clock stops while the operator is idle. Connect the MMIO simulator to the running program.

### Victoria: Extras switch

```mips
# Called by dispatch on X: flip extras_on between 0 and 1
.data
msg_extras_on:  .asciiz "Extras enabled.\n"
msg_extras_off: .asciiz "Extras disabled.\n"
.text
toggle_extras:
    lw   $t0, extras_on
    xori $t0, $t0, 1         # 0 -> 1, 1 -> 0
    sw   $t0, extras_on
    la   $a0, msg_extras_off
    beq  $t0, $zero, toggle_extras_print
    la   $a0, msg_extras_on
toggle_extras_print:
    li   $v0, 4
    syscall
    jr   $ra
```

Extras start off, so the sample output stays exact. Every extra checks `extras_on` before doing anything.

## Extras starter notes

### Ellie: Mission Control gauge

Open **Tools › Bitmap Display**: unit width and height 8, display 256 x 64, base address `0x10040000` (heap), then **Connect to MIPS**. That gives a grid of 32 x 8 units, one word per unit.

```mips
# $a0 = column, $a1 = row, $a2 = colour (0x00RRGGBB)
gauge_pixel:
    li   $t0, 32             # units per row (256 / 8)
    mul  $t1, $a1, $t0       # row * width
    addu $t1, $t1, $a0       # + column
    sll  $t1, $t1, 2         # * 4 bytes per unit
    li   $t2, 0x10040000     # base address
    addu $t1, $t1, $t2
    sw   $a2, 0($t1)
    jr   $ra
```

- Bar length = charge x 32 / MBC (`mul`, then `div` and `mflo`).
- Colours: green `0x0000FF00`, amber `0x00FFBF00`, red `0x00FF0000`.
- Percentage to one decimal place in fixed point: charge x 1000 / MBC gives, say, 583; `div` by 10 gives 58 (`mflo`) and 3 (`mfhi`), printed as `58.3%`.

### Luis: Power forecast

```mips
# $a0 = drain this second. avg_drain is stored x16 (fixed point) so small drains don't round to 0
.data
avg_drain: .word 0
.text
forecast_update:
    sll  $t1, $a0, 4         # drain x 16
    lw   $t0, avg_drain
    addu $t0, $t0, $t1
    sra  $t0, $t0, 1         # new average = (drain + old average) / 2
    sw   $t0, avg_drain
    jr   $ra
```

Time to empty in seconds = charge x 16 / `avg_drain` (`div`, `mflo`). Skip the forecast when `avg_drain` is 0.

### Chen: Rover status register

```mips
# One bit per flag in a single word
.eqv FLAG_ONLINE 1
.eqv FLAG_LOW    2
.eqv FLAG_CAPPED 4
.eqv FLAG_DOCKED 8
.eqv FLAG_SOLAR  16
.data
status: .word 0
.text
    lw   $t0, status
    ori  $t0, $t0, FLAG_LOW      # set a flag
    li   $t1, FLAG_CAPPED
    nor  $t1, $t1, $zero         # invert the mask
    and  $t0, $t0, $t1           # clear a flag
    andi $t2, $t0, FLAG_ONLINE   # test a flag: $t2 != 0 if set
    sw   $t0, status
```

- Low battery when charge x 4 < MBC: `sll` by 2, then `slt`.
- `I` prints the word in binary with syscall 35, then the decoded flags.
- Audio alert: syscall 31 when the low-battery or offline flag turns on.

### Victoria: Mission report counters

```mips
# One counter per command, held in an array
.data
event_counts: .word 0, 0, 0, 0, 0   # C, S, D, T, R
.text
# $a0 = index 0..4 (C=0, S=1, D=2, T=3, R=4)
count_event:
    sll   $t0, $a0, 2        # index x 4 bytes per word
    la    $t1, event_counts
    addu  $t1, $t1, $t0      # address of this counter
    lw    $t2, 0($t1)
    addiu $t2, $t2, 1
    sw    $t2, 0($t1)
    jr    $ra

# TODO: record_event maps the command letter to an index, then calls count_event
# TODO: report_print shows the counts when extras_on == 1
```

`record_event` is only called after a successful command, so rejected and invalid commands are never counted.
