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
