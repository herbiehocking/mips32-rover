# Rover Power Controller - standalone MARS 4.5 submission.
# Assemble this file only. Delayed branching OFF, popup input OFF.
# Both default entry and "Initialize Program Counter to global main" work.
# Connect Tools > Keyboard and Display MMIO Simulator to MIPS before Run.
# Enter PDR, MBC and IBC in Run I/O. Type commands in the MMIO keyboard.
# X toggles extras, I shows status when enabled, Q prints the enabled report.
# Optional Bitmap Display: 8x8 units, 256x64 pixels, base 0x10040000. Connect before Run.

        .text
        .globl main
main:
        jal  config_read            # Ellie: stores PDR, MBC, IBC and prints the summary
        lw   $t0, IBC
        sw   $t0, charge            # charge = IBC
        sw   $zero, offline         # start online
        jal  event_loop             # Jin: returns once Q has been handled
        li   $v0, 10                # exit
        syscall

# ===== src\data.asm =====
# data.asm (Herbie): shared state and every message, used by all modules.
# Never retype a message: load its label (la $a0, msg_x). Text is copied exactly from the brief.
# Complete lines end with \n; parts that continue on the same line do not.

        .data

# ---------- Shared state (docs/architecture.md, Shared state) ----------
        .globl charge, IBC, PDR, MBC, elapsed, offline, reset_skip, extras_on, command_buffer
charge:         .word 0         # current charge, always 0 to MBC; only add_charge/subtract_charge change it
IBC:            .word 5         # initial battery charge (restored by R)
PDR:            .word 1         # power drain rate, units per second
MBC:            .word 15        # maximum battery capacity
elapsed:        .word 0         # seconds since telemetry began
offline:        .word 0         # 1 when offline, else 0
reset_skip:     .word 0         # 1 if R was used this second (skip that drain)
extras_on:      .word 0         # 1 when extras are switched on with X
command_buffer: .space 64       # typed line, null-terminated, no newline

# ---------- Messages (docs/architecture.md, Messages) ----------
        .globl msg_banner, msg_ask_pdr, msg_ask_mbc, msg_ask_ibc
        .globl msg_cfg_pdr, msg_cfg_mbc, msg_cfg_ibc, msg_online
        .globl msg_prompt, msg_t_open, msg_colon, msg_t_charge, msg_slash, msg_offline_tag
        .globl msg_recharge, msg_solar, msg_dock, msg_traverse, msg_units
        .globl msg_err_cap, msg_err_offline, msg_err_rejected, msg_err_invalid
        .globl msg_reset, msg_quit, msg_extras_on, msg_extras_off, msg_newline

# Ellie: startup
msg_banner:       .asciiz "=== ROVER POWER CONTROLLER v1.0 ===\n"
msg_ask_pdr:      .asciiz "Enter power drain rate PDR (units/sec) [default 1]: "
msg_ask_mbc:      .asciiz "Enter maximum battery capacity MBC [default 15]: "
msg_ask_ibc:      .asciiz "Enter initial battery charge IBC [default 5]: "
msg_cfg_pdr:      .asciiz "\nConfiguration accepted. PDR = "    # leading \n gives the blank line
msg_cfg_mbc:      .asciiz ", MBC = "
msg_cfg_ibc:      .asciiz ", IBC = "                            # then the IBC value, then msg_newline
msg_online:       .asciiz "Rover online. Beginning telemetry.\n"

# Jin: prompt and telemetry ([t=mm:ss] Charge: c/MBC)
msg_prompt:       .asciiz "Command (C n | S n | D n | T n | R | Q): "
msg_t_open:       .asciiz "[t="
msg_colon:        .asciiz ":"
msg_t_charge:     .asciiz "] Charge: "
msg_slash:        .asciiz "/"
msg_offline_tag:  .asciiz "  -- ROVER OFFLINE --\n"             # two leading spaces; ends the line

# Luis: charging confirmations (then n, then msg_units)
msg_recharge:     .asciiz "Recharge accepted: +"
msg_solar:        .asciiz "Solar array aligned: +"
msg_dock:         .asciiz "Docked at charging station: +"
msg_err_cap:      .asciiz "Error, maximum battery capacity reached! Capped to the Max.\n"

# Chen: traverse, offline and reset
msg_traverse:     .asciiz "Traverse executed: -"
msg_err_offline:  .asciiz "Error, charge level equal to or less than 0. Rover is offline!\n"
msg_reset:        .asciiz "Systems reset. Rover back online.\n"

# Luis and Chen: ends every confirmation
msg_units:        .asciiz " units.\n"

# Herbie: dispatch and quit
msg_err_rejected: .asciiz "Rover is offline. Perform a reset (R) to continue.\n"
msg_err_invalid:  .asciiz "Invalid command. Use C n | S n | D n | T n | R | Q.\nn should be positive\n"
msg_quit:         .asciiz "Telemetry link closed. Mission session ended.\n"

# Victoria: extras switch
msg_extras_on:    .asciiz "Extras enabled.\n"
msg_extras_off:   .asciiz "Extras disabled.\n"

# Anyone: ends a line that finishes with a number
msg_newline:      .asciiz "\n"


# ===== src\loop.asm =====
# loop.asm (Jin): the event loop (keyboard and clock) and the telemetry line.
#
# Console layout: the prompt stays on the last line with whatever has been typed.
# A telemetry line always starts on a fresh line, then the prompt and the typed
# text are printed again underneath it:
#
#   Command (C n | S n | D n | T n | R | Q): C 6
#   Recharge accepted: +6 units.
#   [t=00:04] Charge: 6/20
#   Command (C n | S n | D n | T n | R | Q):

        .data
event_loop_len:   .word 0       # characters typed so far into command_buffer
event_loop_next:  .word 0       # syscall 30 time (low word, ms) when the next tick is due
event_loop_bol:   .word 1       # 1 when the console cursor is at the start of a line

        .text
        .globl event_loop, print_telemetry, event_loop_bol

# event_loop: run until Q.
#   In:  nothing
#   Out: returns once dispatch gives $v0 = 1 (quit)
#   Polls the MMIO keyboard (0xFFFF0000 / 0xFFFF0004) and the syscall 30 clock.
#   On Enter: parse_command(command_buffer), then dispatch(letter, n).
#   Every second: tick, once per elapsed second, so missed seconds are caught up.
event_loop:
        addi $sp, $sp, -4
        sw   $ra, 0($sp)

        sw   $zero, event_loop_len      # empty line to start with
        la   $t0, command_buffer
        sb   $zero, 0($t0)

        li   $v0, 30                    # first tick is due one second from now
        syscall
        addiu $a0, $a0, 1000
        sw   $a0, event_loop_next

        jal  event_loop_prompt          # show the prompt straight away

event_loop_clock:
        li   $v0, 30                    # $a0 = now (low word, ms)
        syscall
        lw   $t0, event_loop_next
        subu $t1, $a0, $t0              # now - due; still correct when the low word wraps
        bltz $t1, event_loop_keys       # not due yet

        addiu $t0, $t0, 1000            # schedule the following second
        sw   $t0, event_loop_next
        jal  event_loop_newline         # anything tick prints starts on a fresh line
        jal  tick                       # Herbie: drain, print_telemetry, extras
        j    event_loop_clock           # catch up if more than one second has passed

event_loop_keys:
        jal  poll_keyboard              # $v0 = 1 when Enter completed a line
        beq  $v0, $zero, event_loop_clock

        la   $a0, command_buffer
        jal  parse_command              # Luis: $v0 = letter or 0, $v1 = n
        move $a0, $v0
        move $a1, $v1
        jal  dispatch                   # Herbie: $v0 = 1 if quit
        move $t0, $v0

        sw   $zero, event_loop_len      # clear the line for the next command
        la   $t1, command_buffer
        sb   $zero, 0($t1)

        beq  $t0, $zero, event_loop_clock

        lw   $ra, 0($sp)                # Q: back to main
        addi $sp, $sp, 4
        jr   $ra

# poll_keyboard: take at most one key from the MMIO keyboard, without waiting.
#   In:  nothing
#   Out: $v0 = 1 when Enter was pressed (command_buffer holds the line), else 0
#   Printable keys are stored in command_buffer (kept null-terminated) and echoed
#   with syscall 11. Backspace redraws the edited line on a fresh line
#   because Run I/O cannot erase the preceding echo.
#   Other control keys and keys past 63 characters are ignored.
poll_keyboard:
        li   $t0, 0xFFFF0000
        lw   $t1, 0($t0)                # receiver control: bit 0 = key ready
        andi $t1, $t1, 1
        beq  $t1, $zero, poll_keyboard_none
        lw   $t2, 4($t0)                # receiver data: the key
        andi $t2, $t2, 255

        li   $t3, 10                    # '\n'
        beq  $t2, $t3, poll_keyboard_enter
        li   $t3, 13                    # '\r'
        beq  $t2, $t3, poll_keyboard_enter
        li   $t3, 8                     # backspace
        beq  $t2, $t3, poll_keyboard_back
        li   $t3, 127                   # delete
        beq  $t2, $t3, poll_keyboard_back
        slti $t3, $t2, 32               # other control keys
        bne  $t3, $zero, poll_keyboard_none

        lw   $t3, event_loop_len
        slti $t4, $t3, 63               # leave room for the 0 byte
        beq  $t4, $zero, poll_keyboard_none
        la   $t4, command_buffer
        addu $t4, $t4, $t3
        sb   $t2, 0($t4)                # store the key
        sb   $zero, 1($t4)              # keep the line terminated
        addiu $t3, $t3, 1
        sw   $t3, event_loop_len

        # A second command can begin before the next telemetry tick.
        lw   $t0, event_loop_bol
        bnez $t0, poll_redraw
        move $a0, $t2                   # echo
        li   $v0, 11
        syscall
        sw   $zero, event_loop_bol

poll_keyboard_none:
        li   $v0, 0
        jr   $ra

poll_keyboard_enter:
        li   $a0, 10                    # end the echoed line
        li   $v0, 11
        syscall
        li   $t3, 1
        sw   $t3, event_loop_bol
        li   $v0, 1                     # command_buffer is already null-terminated
        jr   $ra

poll_keyboard_back:
        lw   $t3, event_loop_len
        beq  $t3, $zero, poll_keyboard_none
        addiu $t3, $t3, -1
        sw   $t3, event_loop_len
        la   $t4, command_buffer
        addu $t4, $t4, $t3
        sb   $zero, 0($t4)
        li   $a0, 10
        li   $v0, 11
        syscall
poll_redraw:
        # Tail call: the prompt echoes the entire buffer, including the new key.
        j    event_loop_prompt

# event_loop_prompt: print msg_prompt and the text typed so far.
event_loop_prompt:
        la   $a0, msg_prompt
        li   $v0, 4
        syscall
        la   $a0, command_buffer
        li   $v0, 4
        syscall
        sw   $zero, event_loop_bol      # cursor is now after the prompt
        move $v0, $zero                # a redraw is not a completed command
        jr   $ra

# event_loop_newline: end the current line if the cursor is not at its start.
event_loop_newline:
        lw   $t0, event_loop_bol
        bne  $t0, $zero, event_loop_newline_done
        li   $a0, 10
        li   $v0, 11
        syscall
        li   $t0, 1
        sw   $t0, event_loop_bol
event_loop_newline_done:
        jr   $ra

# print_telemetry: [t=mm:ss] Charge: c/MBC, plus msg_offline_tag when offline,
#   tick restores the input prompt after all optional output.
#   In:  nothing (reads elapsed, charge, MBC, offline)
#   Out: nothing
print_telemetry:
        addi $sp, $sp, -4
        sw   $ra, 0($sp)

        jal  event_loop_newline         # never print on the prompt line

        la   $a0, msg_t_open            # [t=
        li   $v0, 4
        syscall

        lw   $t0, elapsed               # mm = elapsed / 60, ss = elapsed % 60
        li   $t1, 60
        divu $t0, $t1
        mflo $a0
        jal  print_telemetry_two
        la   $a0, msg_colon
        li   $v0, 4
        syscall
        lw   $t0, elapsed
        li   $t1, 60
        divu $t0, $t1
        mfhi $a0
        jal  print_telemetry_two

        la   $a0, msg_t_charge          # ] Charge:
        li   $v0, 4
        syscall
        lw   $a0, charge
        li   $v0, 1
        syscall
        la   $a0, msg_slash
        li   $v0, 4
        syscall
        lw   $a0, MBC
        li   $v0, 1
        syscall

        la   $a0, msg_newline           # online: end the line
        lw   $t0, offline
        beq  $t0, $zero, print_telemetry_end
        la   $a0, msg_offline_tag       # offline: "  -- ROVER OFFLINE --\n"
print_telemetry_end:
        li   $v0, 4
        syscall
        li   $t0, 1
        sw   $t0, event_loop_bol



        lw   $ra, 0($sp)
        addi $sp, $sp, 4
        jr   $ra

# print_telemetry_two: print $a0 with at least two digits (7 -> 07).
print_telemetry_two:
        move $t0, $a0
        slti $t1, $t0, 10
        beq  $t1, $zero, print_telemetry_two_num
        li   $a0, '0'
        li   $v0, 11
        syscall
print_telemetry_two_num:
        move $a0, $t0
        li   $v0, 1
        syscall
        jr   $ra


# ===== src\config.asm =====
# config.asm (Ellie): startup configuration, number parsing and print helpers.

        .text
        .globl config_read, parse_positive, print_str, print_int

# config_read: banner, ask PDR, MBC, IBC (Enter keeps the default), print the summary.
#   In:  nothing
#   Out: PDR, MBC, IBC stored. IBC > MBC asks for IBC again and keeps the first two.
config_read:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        la    $a0, msg_banner
        jal   print_str

        la    $a0, msg_ask_pdr
        li    $a1, 1
        jal   config_read_value
        sw    $v0, PDR

        la    $a0, msg_ask_mbc
        li    $a1, 15
        jal   config_read_value
        sw    $v0, MBC

config_read_ask_ibc:
        la    $a0, msg_ask_ibc
        li    $a1, 5
        jal   config_read_value
        lw    $t0, MBC
        bgt   $v0, $t0, config_read_ask_ibc
        sw    $v0, IBC

        la    $a0, msg_cfg_pdr
        jal   print_str
        lw    $a0, PDR
        jal   print_int

        la    $a0, msg_cfg_mbc
        jal   print_str
        lw    $a0, MBC
        jal   print_int

        la    $a0, msg_cfg_ibc
        jal   print_str
        lw    $a0, IBC
        jal   print_int

        la    $a0, msg_newline
        jal   print_str
        la    $a0, msg_online
        jal   print_str

        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# Read one configuration value 
# In:  $a0 = address of the prompt, $a1 = default value
# Out: $v0 = accepted value
config_read_value:
        addiu $sp, $sp, -80
        sw    $ra, 76($sp)
        sw    $a0, 72($sp)
        sw    $a1, 68($sp)
        # the first 64 bytes on the stack hold the typed line 

config_read_value_ask:
        lw    $a0, 72($sp)
        jal   print_str

        move  $a0, $sp
        li    $a1, 64
        li    $v0, 8
        syscall

        move  $t0, $sp

config_read_value_find_newline:
        lbu   $t1, 0($t0)
        beqz  $t1, config_read_value_ask
        beq   $t1, 10, config_read_value_end_line
        addiu $t0, $t0, 1
        j     config_read_value_find_newline

config_read_value_end_line:
        sb    $zero, 0($t0)
        beq   $t0, $sp, config_read_value_default

        move  $a0, $sp
        jal   parse_positive
        beqz  $v0, config_read_value_ask
        j     config_read_value_done

config_read_value_default:
        lw    $v0, 68($sp)

config_read_value_done:
        lw    $ra, 76($sp)
        addiu $sp, $sp, 80
        jr    $ra

# parse_positive: read a positive integer from text. 
#   In:  $a0 = address of the text
#   Out: $v0 = the positive integer, or 0 if it is not one (or overflows)

parse_positive:
        move  $t0, $a0          # Address of the character we're reading
        li    $v0, 0            # Running total, also the return value
        li    $t3, 214748364    # Largest safe total before the last digit

parse_positive_loop:
        lbu   $t1, 0($t0)       # Read one character
        beqz  $t1, parse_positive_done

        # ASCII '0' is 48. Convert '0'..'9' into the numbers 0..9.
        addiu $t2, $t1, -48
        sltiu $t4, $t2, 10
        beqz  $t4, parse_positive_invalid

        # Check that total * 10 + digit will fit in a signed 32-bit integer.
        bgt   $v0, $t3, parse_positive_invalid
        bne   $v0, $t3, parse_positive_append
        bgt   $t2, 7, parse_positive_invalid

parse_positive_append:
        mul   $v0, $v0, 10
        addu  $v0, $v0, $t2
        addiu $t0, $t0, 1       # Move to the next character
        j     parse_positive_loop

parse_positive_invalid:
        li    $v0, 0

parse_positive_done:
        jr    $ra

# print_str: print a null-terminated string. 
#   In:  $a0 = string address
print_str:
        li      $v0, 4
        syscall
        jr   $ra

# print_int: print an integer.
#   In:  $a0 = integer
print_int:
        li      $v0, 1
        syscall
        jr   $ra


# ===== src\parse.asm =====
.text
.globl parse_command

############
# COMMANDS #
############

# Returns command in $v0 and argument in $v1
# Invalid commands return 0 in both registers
parse_command:

    lb $t0, 0($a0)
    li $t1, 'C'
    li $t2, 'S'
    li $t3, 'D'
    li $t4, 'T'
    li $t5, 'R'
    li $t6, 'Q'

    # Identify command
    beq $t0, $t1, requires_argument
    beq $t0, $t2, requires_argument
    beq $t0, $t3, requires_argument
    beq $t0, $t4, requires_argument
    beq $t0, $t5, no_argument
    beq $t0, $t6, no_argument
    li $t1, 'I'
    beq $t0, $t1, no_argument
    li $t1, 'X'
    beq $t0, $t1, no_argument

    move $v0, $zero
    move $v1, $zero
    jr $ra

requires_argument:
    move $v0, $t0

    # Check for space after command letter
    lb $t1, 1($a0)
    li $t2, ' '
    bne $t1, $t2, invalid

    li $t2, '\n'
    li $t3, 0       # Number accumulator
    li $t4, 10
    li $t5, '0'
    li $t6, '9'
    li $t7, 214748364

loop:
    lb $t1, 2($a0)

    # Stop at newline or null terminator
    beq $t1, $zero, end
    beq $t1, $t2, end

    # Check that character is a digit
    blt $t1, $t5, invalid
    bgt $t1, $t6, invalid

    # Convert ASCII to integer
    addiu $t1, $t1, -48

    # Check for 32-bit signed integer overflow
    bgt $t3, $t7, invalid
    bne $t3, $t7, convert_digit

    li $t8, 7
    bgt $t1, $t8, invalid

convert_digit:
    # Accumulator = accumulator * 10 + digit
    mul $t3, $t3, $t4
    addu $t3, $t3, $t1
    addiu $a0, $a0, 1
    j loop

end:
    beq $t3, $zero, invalid
    move $v1, $t3
    jr $ra

# R, Q, I and X must have no arguments
no_argument:
    lb $t1, 1($a0)
    li $t2, '\n'
    li $t3, '\0'

    beq $t1, $t2, valid_no_argument
    beq $t1, $t3, valid_no_argument
    j invalid

valid_no_argument:
    move $v0, $t0
    move $v1, $zero
    jr $ra

invalid:
    move $v0, $zero
    move $v1, $zero
    jr $ra


# ===== src\charge.asm =====
.text
.globl add_charge, do_recharge, do_solar, do_dock

do_recharge:

    addi $sp, $sp, -12
    sw $ra, 0($sp)
    sw $fp, 4($sp)
    sw $a0, 8($sp)
    addi $fp, $sp, 4

    jal add_charge

    bne $v0, $zero, no_confirm
    li $v0, 4
    la $a0, msg_recharge
    syscall

    li $v0, 1
    lw $a0, 8($sp)
    syscall

    li $v0, 4
    la $a0, msg_units
    syscall

    li $v0, 1

    j restore

no_confirm:
    li $v0, 1                 # capped commands still count; dispatch measures actual gain

restore:
    lw $ra, 0($sp)
    lw $fp, 4($sp)
    addi $sp, $sp, 12
    jr $ra

do_solar:
    addiu $sp, $sp, -12
    sw $ra, 0($sp)
    sw $fp, 4($sp)
    addiu $fp, $sp, 4

    # Check whether 2n would overflow
    li $t0, 1073741823
    bgt $a0, $t0, solar_too_large

    # Calculate and save 2n
    sll $a0, $a0, 1
    sw $a0, 8($sp)

    jal add_charge
    bne $v0, $zero, solar_no_confirm

    # Print confirmation
    li $v0, 4
    la $a0, msg_solar
    syscall

    li $v0, 1
    lw $a0, 8($sp)
    syscall

    li $v0, 4
    la $a0, msg_units
    syscall

    li $v0, 1
    j solar_restore

solar_too_large:
    # Requested increase exceeds signed 32-bit range
    lw $t0, MBC
    sw $t0, charge

    li $v0, 4
    la $a0, msg_err_cap
    syscall

solar_no_confirm:
    li $v0, 1                 # capped commands still count; dispatch measures actual gain

solar_restore:
    lw $ra, 0($sp)
    lw $fp, 4($sp)
    addiu $sp, $sp, 12
    jr $ra

do_dock:
    addiu $sp, $sp, -12
    sw $ra, 0($sp)
    sw $fp, 4($sp)
    addiu $fp, $sp, 4

    # Check whether 2n would overflow
    li $t0, 1073741823
    bgt $a0, $t0, dock_too_large

    # Calculate and save 2n
    sll $a0, $a0, 1
    sw $a0, 8($sp)

    jal add_charge
    bne $v0, $zero, dock_no_confirm

    # Print confirmation
    li $v0, 4
    la $a0, msg_dock
    syscall

    li $v0, 1
    lw $a0, 8($sp)
    syscall

    li $v0, 4
    la $a0, msg_units
    syscall

    li $v0, 1
    j dock_restore

dock_too_large:
    # Requested increase exceeds signed 32-bit range
    lw $t0, MBC
    sw $t0, charge

    li $v0, 4
    la $a0, msg_err_cap
    syscall

dock_no_confirm:
    li $v0, 1                 # capped commands still count; dispatch measures actual gain

dock_restore:
    lw $ra, 0($sp)
    lw $fp, 4($sp)
    addiu $sp, $sp, 12
    jr $ra

# Input:  $a0 = amount to add
# Output: $v0 = 0 if successful, 1 if capped
# Updates charge in memory
add_charge:
    la $t0, charge
    lw $t1, 0($t0) # current charge

    la $t2, MBC
    lw $t3, 0($t2) # maximum battery capacity

    subu $t4, $t3, $t1
    bgt $a0, $t4, capped_charge

    addu $t1, $t1, $a0
    sw $t1, 0($t0)
    li $v0, 0
    jr $ra

capped_charge:
    sw $t3, 0($t0)

    li $v0, 4
    la $a0, msg_err_cap
    syscall

    li $v0, 1
    jr $ra


# ===== src\drain.asm =====
# drain.asm (Chen): removing charge, going offline, and the T and R commands.

        .data
        .globl extra_drain
extra_drain:    .word 0          # units a traverse removed, added into this second's forecast
msg_trav_warn:  .asciiz "Warning: traverse will exhaust the battery.\n"

        .text
        .globl subtract_charge, do_traverse, do_reset

# subtract_charge: the only way the charge goes down.
#   In:  $a0 = amount (nonnegative)
#   Out: $v0 = 1 if this call reached 0 (prints msg_err_offline), else 0
subtract_charge:
        lw    $t0, charge
        move  $v0, $zero
        beq   $t0, $zero, subtract_charge_done
        sltu  $t1, $t0, $a0          # charge < amount
        bne   $t1, $zero, subtract_charge_zero
        beq   $t0, $a0, subtract_charge_zero
        subu  $t0, $t0, $a0
        sw    $t0, charge
        jr    $ra
subtract_charge_zero:
        sw    $zero, charge
        li    $t2, 1
        sw    $t2, offline
        la    $a0, msg_err_offline
        li    $v0, 4
        syscall
        li    $v0, 1
subtract_charge_done:
        jr    $ra

# do_traverse: T n, removes 3n.
#   In:  $a0 = n
#   Out: $v0 = 1. Prints the confirmation only when the rover stays online.
#   A huge n is compared with the charge before the multiply, so 3n cannot overflow.
do_traverse:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)            # 3n, when it fits
        sw    $s1, 4($sp)            # charge before

        lw    $s1, charge
        beq   $s1, $zero, trav_zero
        li    $t0, 715827882        # above this, 3n does not fit in a signed word
        bgt   $a0, $t0, trav_all
        sltu  $t1, $a0, $s1          # n < charge
        beq   $t1, $zero, trav_all
        sll   $t2, $a0, 1
        addu  $t2, $t2, $a0          # 3n
        move  $s0, $t2
        sltu  $t1, $t2, $s1          # 3n < charge
        beq   $t1, $zero, trav_all
        move  $a0, $s0
        j     trav_warn

trav_all:
        move  $a0, $s1               # remove whatever is left
        j     trav_warn

trav_zero:
        move  $a0, $zero
        j     trav_go

trav_warn:
        lw    $t0, extras_on
        beq   $t0, $zero, trav_go
        lw    $t1, charge
        sltu  $t2, $a0, $t1          # still online afterwards
        bne   $t2, $zero, trav_go
        sw    $a0, 0($sp)
        la    $a0, msg_trav_warn
        jal   print_str
        lw    $a0, 0($sp)

trav_go:
        sw    $a0, 0($sp)
        jal   subtract_charge
        lw    $t0, charge
        subu  $t2, $s1, $t0          # units this traverse actually removed
        lw    $t3, extra_drain
        addu  $t3, $t3, $t2
        sw    $t3, extra_drain
        bne   $v0, $zero, trav_done  # offline: the error is already printed
        beq   $s1, $zero, trav_done
        la    $a0, msg_traverse
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, msg_units
        jal   print_str

trav_done:
        li    $v0, 1
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# do_reset: R, charge = IBC, back online, reset_skip = 1.
#   Out: $v0 = 1. Prints msg_reset. Clears the forecast average.
do_reset:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        lw    $t0, IBC
        sw    $t0, charge
        sw    $zero, offline
        li    $t1, 1
        sw    $t1, reset_skip
        sw    $zero, extra_drain
        la    $a0, msg_reset
        jal   print_str
        jal   forecast_reset

        li    $v0, 1
        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra


# ===== src\forecast.asm =====
# forecast.asm (Luis): average consumption and time to empty.
# extras_after_tick passes the natural drain. extra_drain (Chen) holds
# units a traverse removed in this same second, so the average sees both
# once. R clears the average through forecast_reset.

.data
# Power forecast
avg_drain: .word 0
forecast1: .asciiz "Estimated time to empty: "
forecast2: .asciiz " seconds.\n"
forecast_unknown: .asciiz "Estimated time to empty: unavailable.\n"

.text
.globl forecast_update, forecast_print, forecast_reset

##################
# EXTRA FEATURES #
##################

#Power forecast
# Input: $a0 = units consumed this second
# Updates average drain using fixed-point arithmetic
forecast_update:

    # Natural drain plus a traverse in this same second, counted once.
    lw $t0, extra_drain
    addu $a0, $a0, $t0

    # Ignore periods without consumption
    blez $a0, fu_end

    # Convert consumption to fixed point (x16)
    # Cap very large values to avoid overflow
    li $t6, 134217727
    bgt $a0, $t6, fu_large

    sll $t1, $a0, 4
    j fu_calc

fu_large:
    li $t1, 2147483632

fu_calc:
    lw $t0, avg_drain

    # First observation sets the initial average
    beq $t0, $zero, fu_first

    # Average = (old average + new consumption) / 2
    # Calculate without overflowing
    srl $t2, $t0, 1
    srl $t3, $t1, 1
    addu $t2, $t2, $t3

    andi $t4, $t0, 1
    andi $t5, $t1, 1
    and $t4, $t4, $t5
    addu $t2, $t2, $t4

    sw $t2, avg_drain
    jr $ra

fu_first:
    sw $t1, avg_drain

fu_end:
    jr $ra

# R starts the average over, so the next life does not inherit the old rate.
forecast_reset:
    sw $zero, avg_drain
    jr $ra

# Prints estimated seconds until battery reaches zero
forecast_print:

    lw $t0, charge
    beq $t0, $zero, fp_empty

    lw $t1, avg_drain
    beq $t1, $zero, fp_unknown

    # Calculate charge * 16 / avg_drain
    # Use division and remainder to avoid overflow
    divu $t0, $t1
    mflo $t2
    mfhi $t3

    li $t4, 4

fp_loop:
    sll $t2, $t2, 1
    sll $t3, $t3, 1

    sltu $t5, $t3, $t1
    bne $t5, $zero, fp_next

    subu $t3, $t3, $t1
    addiu $t2, $t2, 1

fp_next:
    addiu $t4, $t4, -1
    bgtz $t4, fp_loop

    j fp_show

fp_empty:
    move $t2, $zero

fp_show:
    li $v0, 4
    la $a0, forecast1
    syscall

    li $v0, 1
    move $a0, $t2
    syscall

    li $v0, 4
    la $a0, forecast2
    syscall

    jr $ra

fp_unknown:
    li $v0, 4
    la $a0, forecast_unknown
    syscall
    jr $ra


# ===== src\report.asm =====
# report.asm (Victoria): the mission report printed on Q when extras are on.
# Counters for C S D T R, energy gained and spent, lowest and highest charge,
# seconds offline, then Luis's forecast_print.
# Everything here returns at once while extras_on is 0.

        .data
event_counts:     .word 0, 0, 0, 0, 0     # C, S, D, T, R
energy_gained:    .word 0
energy_spent:     .word 0
min_charge:       .word 0
max_charge:       .word 0
offline_seconds:  .word 0
report_ready:     .word 0                 # 0 until the first charge sample

report_labels:    .word msg_report_c, msg_report_s, msg_report_d, msg_report_t, msg_report_r

msg_report_banner:  .asciiz "=== MISSION REPORT ===\n"
msg_report_c:       .asciiz "Commands: C "
msg_report_s:       .asciiz "  S "
msg_report_d:       .asciiz "  D "
msg_report_t:       .asciiz "  T "
msg_report_r:       .asciiz "  R "
msg_report_gained:  .asciiz "\nEnergy gained: "
msg_report_spent:   .asciiz "\nEnergy spent: "
msg_report_low:     .asciiz "\nLowest charge: "
msg_report_high:    .asciiz "\nHighest charge: "
msg_report_offline: .asciiz "\nSeconds offline: "
msg_report_units:   .asciiz " units"

        .text
        .globl report_update, report_print, report_command, report_span

# report_command: count one successful command and the energy it moved.
#   In:  $a0 = command letter, $a1 = signed change in charge (after - before)
#   Called from record_event. R is counted and does not change the energy totals.
report_command:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, 8($sp)
        sw    $a1, 4($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_command_out

        lw    $a0, 8($sp)
        li    $t1, 'C'
        beq   $a0, $t1, report_command_c
        li    $t1, 'S'
        beq   $a0, $t1, report_command_s
        li    $t1, 'D'
        beq   $a0, $t1, report_command_d
        li    $t1, 'T'
        beq   $a0, $t1, report_command_t
        li    $t1, 'R'
        beq   $a0, $t1, report_command_r
        j     report_command_out

report_command_c:
        li    $a0, 0
        j     report_command_tally
report_command_s:
        li    $a0, 1
        j     report_command_tally
report_command_d:
        li    $a0, 2
        j     report_command_tally
report_command_t:
        li    $a0, 3
        j     report_command_tally
report_command_r:
        li    $a0, 4

report_command_tally:
        jal   count_event

        lw    $t0, 8($sp)               # letter
        lw    $t1, 4($sp)               # signed change
        li    $t2, 'R'
        beq   $t0, $t2, report_command_span
        li    $t2, 'T'
        beq   $t0, $t2, report_command_spent
        blez  $t1, report_command_span
        lw    $t3, energy_gained
        addu  $t3, $t3, $t1
        sw    $t3, energy_gained
        j     report_command_span

report_command_spent:
        move  $t2, $t1
        bgez  $t2, report_command_add_spent
        subu  $t2, $zero, $t2           # traverse passes a negative change
report_command_add_spent:
        lw    $t3, energy_spent
        addu  $t3, $t3, $t2
        sw    $t3, energy_spent

report_command_span:
        jal   report_span

report_command_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# count_event: add 1 to event_counts[$a0], index 0..4.
count_event:
        sll   $t0, $a0, 2
        la    $t1, event_counts
        addu  $t1, $t1, $t0
        lw    $t2, 0($t1)
        addiu $t2, $t2, 1
        sw    $t2, 0($t1)
        jr    $ra

# report_span: fold the current charge into the lowest/highest sample.
report_span:
        lw    $t0, charge
        lw    $t1, report_ready
        beq   $t1, $zero, report_span_seed
        lw    $t2, min_charge
        bge   $t0, $t2, report_span_high
        sw    $t0, min_charge
report_span_high:
        lw    $t2, max_charge
        ble   $t0, $t2, report_span_out
        sw    $t0, max_charge
        j     report_span_out
report_span_seed:
        li    $t1, 1
        sw    $t1, report_ready
        sw    $t0, min_charge
        sw    $t0, max_charge
report_span_out:
        jr    $ra

# report_update: one second has been applied.
#   In:  $a0 = units actually removed this second (0 if drain was skipped)
report_update:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, 8($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_update_out

        jal   report_span

        lw    $a0, 8($sp)
        blez  $a0, report_update_offline
        lw    $t1, energy_spent
        addu  $t1, $t1, $a0
        sw    $t1, energy_spent

report_update_offline:
        lw    $t0, offline
        beq   $t0, $zero, report_update_out
        lw    $t1, offline_seconds
        addiu $t1, $t1, 1
        sw    $t1, offline_seconds

report_update_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# report_print: print the report, then Luis's forecast.
#   Called on Q. Returns at once when extras are off, so the sample output stays exact.
report_print:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_print_out

        jal   report_span
        la    $a0, msg_report_banner
        jal   print_str

        move  $s0, $zero
report_print_loop:
        slti  $t0, $s0, 5
        beq   $t0, $zero, report_print_stats
        sll   $t1, $s0, 2
        la    $t2, report_labels
        addu  $t2, $t2, $t1
        lw    $a0, 0($t2)
        jal   print_str
        sll   $t1, $s0, 2
        la    $t2, event_counts
        addu  $t2, $t2, $t1
        lw    $a0, 0($t2)
        jal   print_int
        addiu $s0, $s0, 1
        j     report_print_loop

report_print_stats:
        la    $a0, msg_report_gained
        jal   print_str
        lw    $a0, energy_gained
        jal   print_int
        la    $a0, msg_report_units
        jal   print_str

        la    $a0, msg_report_spent
        jal   print_str
        lw    $a0, energy_spent
        jal   print_int
        la    $a0, msg_report_units
        jal   print_str

        la    $a0, msg_report_low
        jal   print_str
        lw    $a0, min_charge
        jal   print_int

        la    $a0, msg_report_high
        jal   print_str
        lw    $a0, max_charge
        jal   print_int

        la    $a0, msg_report_offline
        jal   print_str
        lw    $a0, offline_seconds
        jal   print_int

        la    $a0, msg_newline
        jal   print_str
        jal   forecast_print

report_print_out:
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra


# ===== src\extras.asm =====
# extras.asm (Victoria): the X command that switches the extras on and off.

        .text
        .globl toggle_extras

# toggle_extras: flip extras_on, print msg_extras_on or msg_extras_off.
#   Extras start off. Turning them on records the charge at that moment,
#   so the mission report has a starting low/high.
toggle_extras:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        lw    $t0, extras_on
        xori  $t0, $t0, 1
        sw    $t0, extras_on
        beq   $t0, $zero, toggle_extras_off

        jal   report_span
        jal   flags_update           # I can arrive before the first tick
        la    $a0, msg_extras_on
        j     toggle_extras_print

toggle_extras_off:
        la    $a0, msg_extras_off

toggle_extras_print:
        jal   print_str

        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra


# ===== src\gauge.asm =====
# gauge.asm (Ellie): extra, the Mission Control gauge on the Bitmap Display.
# Tools > Bitmap Display: unit 8x8, display 256x64, base 0x10040000, then Connect.
# That is 32 columns by 8 rows. A text bar and a one-decimal percentage are
# printed as well, so the reading is still there with the display disconnected.

        .data
msg_gauge_open: .asciiz "Gauge: ["
msg_gauge_mid:  .asciiz "] "
msg_gauge_dot:  .asciiz "."
msg_gauge_pct:  .asciiz "%\n"

        .text
        .globl gauge_update

# gauge_update: redraw the bar for the current charge.
gauge_update:
        addiu $sp, $sp, -24
        sw    $ra, 20($sp)
        sw    $s0, 16($sp)           # column or text index
        sw    $s1, 12($sp)           # bar length in columns
        sw    $s2, 8($sp)            # colour
        sw    $s3, 4($sp)            # row

        lw    $t0, extras_on
        beq   $t0, $zero, gauge_out
        lw    $t1, MBC
        beq   $t1, $zero, gauge_out

        lw    $t0, charge
        addiu $t2, $t1, 3           # ceil(MBC / 4) fits after unsigned shift
        srl   $t2, $t2, 2
        sltu  $t3, $t0, $t2
        bne   $t3, $zero, gauge_red
        addiu $t2, $t1, 1
        srl   $t2, $t2, 1           # ceil(MBC / 2)
        sltu  $t3, $t0, $t2
        bne   $t3, $zero, gauge_amber
        li    $s2, 0x0000FF00
        j     gauge_length
gauge_red:
        li    $s2, 0x00FF0000
        j     gauge_length
gauge_amber:
        li    $s2, 0x00FFBF00

gauge_length:
        li    $a0, 32
        jal   gauge_scaled
        move  $s1, $v0

        move  $s3, $zero
gauge_row:
        slti  $t0, $s3, 8
        beq   $t0, $zero, gauge_text
        move  $s0, $zero
gauge_col:
        slti  $t0, $s0, 32
        beq   $t0, $zero, gauge_next_row
        move  $a0, $s0
        move  $a1, $s3
        li    $a2, 0x00101820        # empty cell
        slt   $t0, $s0, $s1
        beq   $t0, $zero, gauge_paint
        move  $a2, $s2
gauge_paint:
        jal   gauge_pixel
        addiu $s0, $s0, 1
        j     gauge_col
gauge_next_row:
        addiu $s3, $s3, 1
        j     gauge_row

gauge_text:
        la    $a0, msg_gauge_open
        jal   print_str
        li    $a0, 1000
        jal   gauge_scaled
        sw    $v0, 0($sp)            # tenths of a percent
        li    $t2, 100
        divu  $v0, $t2
        mflo  $s0                    # filled text marks
        move  $s3, $zero
gauge_mark:
        slti  $t0, $s3, 10
        beq   $t0, $zero, gauge_percent
        li    $a0, '-'
        slt   $t0, $s3, $s0
        beq   $t0, $zero, gauge_mark_ch
        li    $a0, '#'
gauge_mark_ch:
        li    $v0, 11
        syscall
        addiu $s3, $s3, 1
        j     gauge_mark

gauge_percent:
        la    $a0, msg_gauge_mid
        jal   print_str
        lw    $t2, 0($sp)
        li    $t3, 10
        divu  $t2, $t3
        mflo  $a0
        mfhi  $s0                    # one decimal digit
        jal   print_int
        la    $a0, msg_gauge_dot
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, msg_gauge_pct
        jal   print_str
        li    $t0, 1
        sw    $t0, event_loop_bol    # the line is finished, so the next tick does not add a blank line

gauge_out:
        lw    $s3, 4($sp)
        lw    $s2, 8($sp)
        lw    $s1, 12($sp)
        lw    $s0, 16($sp)
        lw    $ra, 20($sp)
        addiu $sp, $sp, 24
        jr    $ra

# Return floor(charge * scale / MBC) in $v0 for scale $a0 = 32 or 1000.
# Start with the high word as remainder. Feed in the low word one bit
# at a time. Since remainder < MBC <= INT_MAX, doubling fits unsigned.
gauge_scaled:
        lw    $t0, charge
        lw    $t1, MBC
        multu $t0, $a0
        mfhi  $t2
        mflo  $v0
        li    $t3, 32
gauge_div_bit:
        srl   $t4, $v0, 31
        sll   $t2, $t2, 1
        or    $t2, $t2, $t4
        sll   $v0, $v0, 1
        sltu  $t4, $t2, $t1
        bnez  $t4, gauge_next_bit
        subu  $t2, $t2, $t1
        ori   $v0, $v0, 1
gauge_next_bit:
        addiu $t3, $t3, -1
        bnez  $t3, gauge_div_bit
        jr    $ra

# gauge_pixel: store one unit. $a0 = column, $a1 = row, $a2 = colour 0x00RRGGBB.
gauge_pixel:
        li    $t0, 32
        mul   $t1, $a1, $t0
        addu  $t1, $t1, $a0
        sll   $t1, $t1, 2
        li    $t2, 0x10040000
        addu  $t1, $t1, $t2
        sw    $a2, 0($t1)
        jr    $ra


# ===== src\status.asm =====
# status.asm (Chen): extra, the rover status register and the I command.
# One word, packed with masks. I prints it in binary, then the decoded flags,
# then Luis's forecast. A tone plays when low-battery or offline turns on.

        .eqv FLAG_ONLINE 1
        .eqv FLAG_LOW    2
        .eqv FLAG_CAPPED 4
        .eqv FLAG_DOCKED 8
        .eqv FLAG_SOLAR  16

        .data
        .globl last_letter
status:       .word 0
last_letter:  .word 0          # latest successful command, so dock/solar survive a tick
msg_status:   .asciiz "Status: "
msg_flag_online: .asciiz "\nOnline: "
msg_low:      .asciiz "\nLow battery: "
msg_capped:   .asciiz "\nAt capacity: "
msg_docked:   .asciiz "\nDocked: "
msg_flag_solar: .asciiz "\nSolar aligned: "
msg_yes:      .asciiz "yes"
msg_no:       .asciiz "no"
msg_low_warn: .asciiz "Low battery: below 25% of capacity.\n"

        .text
        .globl do_info, flags_update

# do_info: I, print the status word and the flags, then forecast_print.
do_info:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, do_info_out

        la    $a0, msg_status
        jal   print_str
        lw    $a0, status
        li    $v0, 35
        syscall

        la    $a0, msg_flag_online
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_ONLINE
        jal   status_yesno

        la    $a0, msg_low
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_LOW
        jal   status_yesno

        la    $a0, msg_capped
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_CAPPED
        jal   status_yesno

        la    $a0, msg_docked
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_DOCKED
        jal   status_yesno

        la    $a0, msg_flag_solar
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_SOLAR
        jal   status_yesno

        la    $a0, msg_newline
        jal   print_str
        jal   forecast_print

do_info_out:
        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# status_yesno: print yes when $a0 is nonzero.
status_yesno:
        beq   $a0, $zero, status_yesno_no
        la    $a0, msg_yes
        j     status_yesno_print
status_yesno_no:
        la    $a0, msg_no
status_yesno_print:
        li    $v0, 4
        syscall
        jr    $ra

# flags_update: rebuild the status word from the rover and the last command.
#   Warns once when low battery turns on, and plays a tone when low or offline turns on.
flags_update:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)            # previous word
        sw    $s1, 4($sp)            # new word

        lw    $t0, extras_on
        beq   $t0, $zero, flags_out

        lw    $s0, status
        move  $s1, $zero

        lw    $t0, offline
        bne   $t0, $zero, flags_low
        ori   $s1, $s1, FLAG_ONLINE

flags_low:
        lw    $t0, charge
        lw    $t1, MBC
        addiu $t2, $t1, 3
        srl   $t2, $t2, 2           # charge < ceil(MBC / 4)
        sltu  $t3, $t0, $t2
        beq   $t3, $zero, flags_cap
        ori   $s1, $s1, FLAG_LOW

flags_cap:
        bne   $t0, $t1, flags_mode
        ori   $s1, $s1, FLAG_CAPPED

flags_mode:
        lw    $t4, last_letter
        li    $t5, 'S'
        bne   $t4, $t5, flags_dock
        ori   $s1, $s1, FLAG_SOLAR
        j     flags_store
flags_dock:
        li    $t5, 'D'
        bne   $t4, $t5, flags_store
        ori   $s1, $s1, FLAG_DOCKED

flags_store:
        sw    $s1, status

        andi  $t0, $s0, FLAG_LOW
        bne   $t0, $zero, flags_offline_tone
        andi  $t0, $s1, FLAG_LOW
        beq   $t0, $zero, flags_offline_tone
        la    $a0, msg_low_warn
        jal   print_str
        li    $v0, 31
        li    $a0, 67
        li    $a1, 400
        li    $a2, 12
        li    $a3, 100
        syscall

flags_offline_tone:
        andi  $t0, $s0, FLAG_ONLINE
        beq   $t0, $zero, flags_out
        andi  $t0, $s1, FLAG_ONLINE
        bne   $t0, $zero, flags_out
        li    $v0, 31
        li    $a0, 48
        li    $a1, 700
        li    $a2, 16
        li    $a3, 120
        syscall

flags_out:
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra


# ===== src\main.asm =====
# main.asm (Herbie): entry point, command dispatch, the one-second tick and the extras hooks.
# Run with Settings > Assemble all files in directory, and
# Settings > Initialize Program Counter to global 'main' if defined.

        .text
        .globl dispatch, tick, record_event, extras_after_tick

# dispatch: run one parsed command.
#   In:  $a0 = command letter (0 if invalid), $a1 = n
#   Out: $v0 = 1 if the program should quit, else 0
dispatch:
        addiu $sp, $sp, -24
        sw    $ra, 20($sp)
        sw    $s0, 16($sp)          # command letter
        sw    $s1, 12($sp)          # n
        sw    $s2, 8($sp)           # charge before the command
        move  $s0, $a0
        move  $s1, $a1

        # Offline rejection takes precedence over syntax errors.

        lw    $t0, offline
        beq   $t0, $zero, dispatch_online
        li    $t1, 'R'
        beq   $s0, $t1, dispatch_reset
        li    $t1, 'Q'
        beq   $s0, $t1, dispatch_quit
        la    $a0, msg_err_rejected
        jal   print_str
        j     dispatch_zero

dispatch_online:
        li    $t1, 'C'
        beq   $s0, $t1, dispatch_recharge
        li    $t1, 'S'
        beq   $s0, $t1, dispatch_solar
        li    $t1, 'D'
        beq   $s0, $t1, dispatch_dock
        li    $t1, 'T'
        beq   $s0, $t1, dispatch_traverse
        li    $t1, 'R'
        beq   $s0, $t1, dispatch_reset
        li    $t1, 'Q'
        beq   $s0, $t1, dispatch_quit
        li    $t1, 'X'
        beq   $s0, $t1, dispatch_extras
        li    $t1, 'I'
        beq   $s0, $t1, dispatch_info

dispatch_invalid:
        la    $a0, msg_err_invalid
        jal   print_str
        j     dispatch_zero

dispatch_recharge:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_recharge
        j     dispatch_result
dispatch_solar:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_solar
        j     dispatch_result
dispatch_dock:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_dock
        j     dispatch_result
dispatch_traverse:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_traverse
        j     dispatch_result
dispatch_reset:
        lw    $s2, charge
        jal   do_reset
        j     dispatch_result

# $v0 = 1 means the command succeeded. Record the actual charge delta.
dispatch_result:
        beq   $v0, $zero, dispatch_zero
        lw    $t0, charge
        sub   $a1, $t0, $s2
        move  $a0, $s0
        jal   record_event
dispatch_zero:
        move  $v0, $zero
        j     dispatch_done

dispatch_extras:
        jal   toggle_extras
        j     dispatch_zero

dispatch_info:
        lw    $t0, extras_on
        beq   $t0, $zero, dispatch_invalid
        jal   do_info
        j     dispatch_zero

dispatch_quit:
        jal   report_print            # returns at once when extras are off
        la    $a0, msg_quit
        jal   print_str
        li    $v0, 1

dispatch_done:
        lw    $s2, 8($sp)
        lw    $s1, 12($sp)
        lw    $s0, 16($sp)
        lw    $ra, 20($sp)
        addiu $sp, $sp, 24
        jr    $ra

# tick: one second has passed.
#   In:  nothing
#   Out: nothing
tick:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)
        sw    $s1, 4($sp)

        lw    $t0, elapsed
        addiu $t0, $t0, 1
        sw    $t0, elapsed

        move  $s1, $zero            # units actually removed this second
        lw    $t0, offline
        bne   $t0, $zero, tick_after_drain
        lw    $t0, reset_skip
        bne   $t0, $zero, tick_after_drain

        lw    $s0, charge
        lw    $a0, PDR
        jal   subtract_charge
        lw    $t0, charge
        subu  $s1, $s0, $t0

tick_after_drain:
        sw    $zero, reset_skip
        jal   print_telemetry
        move  $a0, $s1
        jal   extras_after_tick
        sw    $zero, extra_drain     # forecast has already added this second's traverse
        jal   event_loop_prompt      # always last, including when extras are on
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# record_event: extras hook after a successful command.
#   In:  $a0 = command letter, $a1 = change in charge
#   Keep the latest mode even while statistics are disabled.
#   Calls: Victoria's counters, Chen's flags_update
record_event:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, last_letter
        lw    $t0, extras_on
        beq   $t0, $zero, record_event_out
        jal   report_command

        jal   flags_update
record_event_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# extras_after_tick: extras hook at the end of every tick.
#   In:  $a0 = drain this second
#   Out: nothing. Returns at once when extras_on is 0.
#   Calls: gauge_update, forecast_update, flags_update, report_update
extras_after_tick:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, 8($sp)
        lw    $t0, extras_on
        beq   $t0, $zero, extras_after_tick_out
        jal   gauge_update
        lw    $a0, 8($sp)
        jal   forecast_update
        jal   flags_update
        lw    $a0, 8($sp)
        jal   report_update
extras_after_tick_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra
