# Coding guide

Starter material for each role. The snippets are teaching examples with TODOs, not finished code: complete them yourself and test in MARS. Roles are in [`PLAN.md`](PLAN.md); the procedure contract, decisions and expected output are in [`ARCHITECTURE.md`](ARCHITECTURE.md).

## MARS setup

1. Download MARS and open it (Java required).
2. Create an `.asm` file and practise your own module on its own first.
3. For input polling: **Tools › Keyboard and Display MMIO Simulator › Connect to MIPS**.
4. Assemble and run. Enter the configuration in the Run I/O console, then type commands in the MMIO keyboard.
5. Check every timestamp, charge level and exact English message.

### Working across several files

- Each module lives in its own file under `src/`. Mark labels other files use with `.globl`.
- **Settings › Assemble all files in directory** and **Settings › Initialize Program Counter to global 'main' if defined**.
- Herbie combines everything into the single submission `.asm` and tests it on its own.

## Herbie: Shared state, dispatcher, tick

```mips
# Herbie: shared variables (agree these names first)
.data
charge:     .word 0
IBC:        .word 5
PDR:        .word 1
MBC:        .word 15
elapsed:    .word 0
offline:    .word 0
reset_skip: .word 0
extras_on:  .word 0

.text
main:
    jal config_read        # Ellie fills PDR/MBC/IBC
    lw  $t0, IBC
    sw  $t0, charge
    j   event_loop         # Jin's loop

# Jin's loop calls this when a complete line arrives
# $a0 = command ASCII, $a1 = positive argument
# Remember to SAVE $ra if this procedure calls jal!
dispatch:
    # TODO: reject non-R/Q commands when offline
    # TODO: branch to C/S/D/T/R/Q routines (I only when extras_on)
    # TODO: on success, jal record_event
    jr  $ra

# Jin's loop calls this once per elapsed second
tick:
    # TODO: elapsed + 1
    # TODO: if online and reset_skip == 0: jal subtract_charge ($a0 = PDR)
    # TODO: reset_skip = 0, then jal print_telemetry
    # TODO: jal extras_after_tick
    jr  $ra
```

`.word` stores an integer in memory; `lw` loads, `sw` stores, `jal` calls and `jr $ra` returns. `dispatch` and `tick` call other procedures, so they must save `$ra` on the stack.

## Ellie: Defaults and validation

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
    beq $t0, $t1, use_default
    # TODO: jal parse_positive with $a0 = buffer
    jr  $ra
use_default:
    # TODO: choose default 1, 15 or 5
    jr  $ra
```

`syscall 8` reads a whole line into the buffer, and `lb` loads its first byte. A blank line is just a newline. Save `$ra` before calling `parse_positive`, and reject numbers that overflow.

## Luis: Parse a command

```mips
# Example: read the first ASCII character in a line
# $a0 -> null-terminated command buffer
parse_command:
    lb  $t0, 0($a0)
    li  $t1, 83          # ASCII 'S'
    beq $t0, $t1, saw_s
    # TODO: C D T R Q I, and invalid input
    move $v0, $zero      # 0 = invalid
    jr  $ra
saw_s:
    # TODO: validate EXACTLY one positive integer
    # TODO: call parse_positive, return n in $v1
    li  $v0, 83
    jr  $ra
```

83 is the ASCII code for uppercase S. Real parsing must check the rest of the line: separators, the newline and extra arguments. `add_charge` should also guard against 2n overflowing.

## Chen: Reusable subtraction

```mips
# Input:  $a0 = amount to subtract (nonnegative)
# Output: $v0 = 1 only when this call reaches zero
subtract_charge:
    lw   $t0, charge
    move $v0, $zero
    beq  $t0, $zero, sub_done
    sltu $t1, $t0, $a0   # charge < amount (unsigned)
    bne  $t1, $zero, sub_zero
    beq  $t0, $a0, sub_zero
    subu $t0, $t0, $a0
    sw   $t0, charge
    jr   $ra
sub_zero:
    sw   $zero, charge
    # TODO: set offline = 1 and print the offline error
    li   $v0, 1
sub_done:
    jr   $ra
```

This assumes a validated nonnegative amount. `sltu` compares safely, so the charge never goes negative. Handle 3n overflow in `do_traverse` by comparing n with the remaining charge first.

## Jin: Nonblocking keyboard polling

```mips
# MARS Keyboard and Display MMIO receiver
# 0xFFFF0000 = control; 0xFFFF0004 = data
poll_keyboard:
    li   $t0, 0xFFFF0000
    lw   $t1, 0($t0)
    andi $t1, $t1, 1
    beq  $t1, $zero, no_key
    lw   $t2, 4($t0)      # low byte: received char
    andi $t2, $t2, 255
    # TODO: store character, echo with syscall 11, recognise Enter
no_key:
    jr   $ra

# Time: syscall 30 returns milliseconds (low word in $a0, high in $a1)
# TODO: compare with next_tick; call tick once per missed second
# TODO: after each telemetry line, reprint the prompt and the typed text
```

Do not use blocking `syscall 8` in the main loop, or the clock stops while the operator is idle. Connect the MMIO simulator to the running program.

## Victoria: Mission report counters

```mips
# Victoria: one counter per command, held in an array
.data
event_counts: .word 0, 0, 0, 0, 0   # C, S, D, T, R
.text
# $a0 = index 0..4 (C=0, S=1, D=2, T=3, R=4)
count_event:
    sll   $t0, $a0, 2        # index * 4 bytes per word
    la    $t1, event_counts
    addu  $t1, $t1, $t0      # address of this counter
    lw    $t2, 0($t1)
    addiu $t2, $t2, 1
    sw    $t2, 0($t1)
    jr    $ra

# TODO: record_event maps the command letter to an index, then calls count_event
# TODO: report_print shows the counts when extras_on == 1
```

`record_event` is only called after a successful command, so rejected and invalid commands are never counted. Every extra checks `extras_on` first, so the sample output stays exact when it is off.
