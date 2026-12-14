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
        .globl event_loop, print_telemetry, event_loop_bol, event_loop_prompt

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
