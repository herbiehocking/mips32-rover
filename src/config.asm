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
        # TODO
        li   $v0, 0
        jr   $ra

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
