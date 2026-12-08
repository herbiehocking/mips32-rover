# drain.asm (Chen): removing charge, going offline, and the T and R commands.

        .text
        .globl subtract_charge, do_traverse, do_reset

# subtract_charge: the only way the charge goes down.
#   In:  $a0 = amount
#   Out: $v0 = 1 if this made the rover offline (prints msg_err_offline), else 0
subtract_charge:
        lw $t0, charge
        add $v0, $0, $0
        beq $t0, $0, subtract_charge_done
        sltu $t1, $t0, $a0
        bne $t1, $0, subtract_charge_zero
        beq $t0, $a0, subtract_charge_zero
        subu $t0, $t0, $a0
        sw $t0, charge
        jr $ra
subtract_charge_zero:
        sw $0, charge
        li $t0, 1
        sw $t0, offline
        li $v0, 4
        la $a0, msg_err_offline
        syscall
        li $v0, 1
subtract_charge_done:
        jr $ra

# do_traverse: T n, removes 3n.
#   In:  $a0 = n
#   Out: $v0 = 1 on success. Prints msg_traverse, 3n, msg_units only if still online.
do_traverse:
        #save ra and s0
        addi $sp, $sp, -8
        sw $ra, 4($sp)
        sw $s0, 0($sp)
        #check if n is too big
        lw $t0, charge
        sltu $t1, $a0, $t0
        bne $t1, $0, do_traverse_x3
        add $a0, $t0, $0
do_traverse_x3:
        sll $t2, $a0, 1
        addu $s0, $t2, $a0
        add $a0, $s0, $0
        jal subtract_charge
        lw $t0, offline
        bne $t0, $0, do_traverse_done
        li $v0, 4
        la $a0, msg_traverse
        syscall
        li $v0, 1
        add $a0, $s0, $0
        syscall
        li $v0, 4
        la $a0, msg_units
        syscall
do_traverse_done:
        li   $v0, 1
        lw $s0, 0($sp)
        lw $ra, 4($sp)
        addi $sp, $sp, 8
        jr   $ra

# do_reset: R, charge = IBC, back online, reset_skip = 1.
#   In:  nothing
#   Out: $v0 = 1 on success. Prints msg_reset.
do_reset:
        lw $t0, IBC
        sw $t0, charge
        li $t0, 0
        sw $t0, offline
        li $t1, 1
        sw $t1, reset_skip
        li $v0, 4
        la $a0, msg_reset
        syscall
        li   $v0, 1
        jr   $ra
