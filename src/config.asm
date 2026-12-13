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
