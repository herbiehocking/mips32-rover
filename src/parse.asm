# ===== Command parsing =====

.text
.globl parse_command

# parse_command: read the command letter and its optional argument.
#   In:  $a0 = address of the command string
#   Out: $v0 = command letter, $v1 = argument. Both are 0 for invalid input.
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
