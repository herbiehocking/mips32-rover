# driver.asm: test-only replacement for event_loop (see tests/sample_test.py).
# Plays test_script instead of reading the MMIO keyboard and clock:
# '.' is one second (tick), any other text up to '\n' is a typed command.

        .data
        .globl test_script
test_script:    .space 512          # filled in by sample_test.py

        .text
        .globl event_loop
event_loop:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)
        sw    $s0, 0($sp)
        la    $s0, test_script
        jal   event_loop_prompt

driver_next:
        lb    $t0, 0($s0)
        beq   $t0, $zero, driver_done
        li    $t1, '.'
        bne   $t0, $t1, driver_command
        addiu $s0, $s0, 1
        lw    $t0, event_loop_bol       # tick output starts on a fresh line
        bne   $t0, $zero, driver_tick
        li    $a0, 10
        li    $v0, 11
        syscall
        li    $t0, 1
        sw    $t0, event_loop_bol
driver_tick:
        jal   tick
        j     driver_next

driver_command:
        lw    $t0, event_loop_bol       # as the real loop: prompt again if needed
        beq   $t0, $zero, driver_copy_start
        jal   event_loop_prompt
driver_copy_start:
        la    $t2, command_buffer
driver_copy:
        lb    $t0, 0($s0)
        addiu $s0, $s0, 1
        li    $t1, 10
        beq   $t0, $t1, driver_enter
        sb    $t0, 0($t2)
        addiu $t2, $t2, 1
        move  $a0, $t0                  # echo, as the keyboard would
        li    $v0, 11
        syscall
        j     driver_copy

driver_enter:
        sb    $zero, 0($t2)
        li    $a0, 10
        li    $v0, 11
        syscall
        li    $t0, 1
        sw    $t0, event_loop_bol
        la    $a0, command_buffer
        jal   parse_command
        move  $a0, $v0
        move  $a1, $v1
        jal   dispatch
        la    $t1, command_buffer
        sb    $zero, 0($t1)
        beq   $v0, $zero, driver_next

driver_done:
        lw    $s0, 0($sp)
        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra
