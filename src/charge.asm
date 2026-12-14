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
