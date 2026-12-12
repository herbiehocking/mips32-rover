# TODO before integration:
# Remove testing code.
# Add I and X to the command parser.
# Use the actual PDR and battery values.
# Include T n consumption in the power forecast.
# Update forecast once per second using total consumption
# 	(PDR + 3n if T n is used). Don't count the same drain twice.
# Decide if reset should also reset avg_drain.
# Print forecast with I and in the Q report, only if extras are enabled using X.


.data
prompt: .asciiz "Command (C n | S n | D n | T n | R | Q): "
input: .space 100

charge: .word 5
MBC: .word 15
capped_bat: .asciiz "Error, maximum battery capacity reached! Capped to the Max.\n"
recharge: .asciiz "Recharge accepted: +"
solar: .asciiz "Solar array aligned: +"
dock:  .asciiz "Docked at charging station: +"
units: .asciiz " units.\n"
final_charge: .asciiz "Final charge: "

# Power forecast
avg_drain: .word 0
forecast1: .asciiz "Estimated time to empty: "
forecast2: .asciiz " seconds.\n"
forecast_unknown: .asciiz "Estimated time to empty: unavailable.\n"

.text
.globl main

main:
###########
# TESTING #
###########

# Read command from user
li $v0, 4
la $a0, prompt
syscall

li $v0, 8
la $a0, input
li $a1, 100
syscall

# Call parser with input address
la $a0, input
jal parse_command

# Pass n as the argument
move $a0, $v1

# Identify charging command
li $t0, 'C'
beq $v0, $t0, test_recharge

li $t0, 'S'
beq $v0, $t0, test_solar

li $t0, 'D'
beq $v0, $t0, test_dock

j exit

test_recharge:
	jal do_recharge
	j show_charge

test_solar:
	jal do_solar
	j show_charge

test_dock:
	jal do_dock
	j show_charge

show_charge:
	li $v0, 4
	la $a0, final_charge
	syscall

	lw $a0, charge
	li $v0, 1
	syscall
	
	li $v0, 11
	li $a0, '\n'
	syscall

	# First observation: 2 units
	li $a0, 2
	jal forecast_update

	# Second observation: 4 units
	li $a0, 3
	jal forecast_update

	# Print updated forecast
	jal forecast_print

exit:
	li $v0, 10
	syscall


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


	# R and Q must have no arguments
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
	
	
do_recharge:

	addi $sp, $sp, -12
	sw $ra, 0($sp)
	sw $fp, 4($sp)
	sw $a0, 8($sp)
	addi $fp, $sp, 4
	
	jal add_charge
	
	bne $v0, $zero, no_confirm
	li $v0, 4
	la $a0, recharge
	syscall
	
	li $v0, 1
	lw $a0, 8($sp)
	syscall
	
	li $v0, 4
	la $a0, units
	syscall
	
	li $v0, 1
	
	j restore
	
	no_confirm:
	li $v0, 0
	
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
    	la $a0, solar
    	syscall

    	li $v0, 1
    	lw $a0, 8($sp)
    	syscall

    	li $v0, 4
    	la $a0, units
    	syscall

    	li $v0, 1
    	j solar_restore

	solar_too_large:
    	# Requested increase exceeds signed 32-bit range
    	lw $t0, MBC
    	sw $t0, charge

    	li $v0, 4
    	la $a0, capped_bat
    	syscall

	solar_no_confirm:
    	move $v0, $zero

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
    	la $a0, dock
    	syscall

    	li $v0, 1
    	lw $a0, 8($sp)
    	syscall

    	li $v0, 4
    	la $a0, units
    	syscall

    	li $v0, 1
    	j dock_restore

	dock_too_large:
    	# Requested increase exceeds signed 32-bit range
    	lw $t0, MBC
    	sw $t0, charge

    	li $v0, 4
    	la $a0, capped_bat
    	syscall

	dock_no_confirm:
    	move $v0, $zero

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
    	la $a0, capped_bat
    	syscall
    	
    	li $v0, 1
    	jr $ra

##################   	
# EXTRA FEATURES #
##################

#Power forecast
# Input: $a0 = units consumed this second
# Updates average drain using fixed-point arithmetic
forecast_update:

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


