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
