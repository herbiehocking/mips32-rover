# config.asm (Ellie): startup configuration, number parsing and print helpers.

        .text
        .globl config_read, parse_positive, print_str, print_int

# config_read: banner, ask PDR, MBC, IBC (Enter keeps the default), print the summary.
#   In:  nothing
#   Out: PDR, MBC, IBC stored. IBC > MBC asks for IBC again and keeps the first two.
config_read:
        # TODO: msg_banner, msg_ask_pdr / msg_ask_mbc / msg_ask_ibc with syscall 8
        # TODO: blank line -> default (1, 15, 5); otherwise parse_positive
        # TODO: msg_cfg_pdr, PDR, msg_cfg_mbc, MBC, msg_cfg_ibc, IBC, msg_newline, msg_online
        jr   $ra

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
