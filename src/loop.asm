# loop.asm (Jin): the event loop (keyboard and clock) and the telemetry line.
# Issue #17: blocking version (syscall 8) so commands can be tested early.
# No clock yet: tick/telemetry arrive with MMIO version (#18, #19)
        .text
        .globl event_loop, print_telemetry

# event_loop: run until Q.
#   In:  nothing
#   Out: returns once dispatch gives $v0 = 1 (quit)
#   Prints the prompt, reads a line with syscall 8 into command_buffer, removes
#   the newline, then parse_command (Luis) and dispatch (Herbie).
event_loop:
        addi $sp, $sp, -4
        sw $ra, 0($sp)

event_loop_next:
        la   $a0, msg_prompt
        li   $v0, 4
        syscall

        la   $a0, command_buffer        # blocks until Enter
        li   $a1, 64
        li   $v0, 8
        syscall

        la   $t0, command_buffer        # cut the line at the first '\n' or '\r'
event_loop_strip:
        lb   $t1, 0($t0)
        beq  $t1, $zero, event_loop_run
        li   $t2, 10
        beq  $t1, $t2, event_loop_cut
        li   $t2, 13
        beq  $t1, $t2, event_loop_cut
        addiu $t0, $t0, 1
        j    event_loop_strip
event_loop_cut:
        sb   $zero, 0($t0)

event_loop_run:
        la   $a0, command_buffer
        jal  parse_command              # $v0 = letter or 0, $v1 = n
        move $a0, $v0
        move $a1, $v1
        jal  dispatch                   # $v0 = 1 if quit
        beq  $v0, $zero, event_loop_next

        lw   $ra, 0($sp)
        addi $sp, $sp, 4
        jr   $ra

# print_telemetry: done in #19.
print_telemetry:
        jr   $ra
