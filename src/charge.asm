# charge.asm (Luis): adding charge, with capping, and the C, S and D commands.

        .text
        .globl add_charge, do_recharge, do_solar, do_dock

# add_charge: the only way the charge goes up.
#   In:  $a0 = amount
#   Out: $v0 = 1 if capped at MBC (prints msg_err_cap), else 0
add_charge:
        # TODO
        li   $v0, 0
        jr   $ra

# do_recharge: C n, adds n.
#   In:  $a0 = n
#   Out: $v0 = 1 on success. Prints msg_recharge, n, msg_units only if not capped.
do_recharge:
        # TODO
        li   $v0, 1
        jr   $ra

# do_solar: S n, adds 2n.
#   In:  $a0 = n
#   Out: $v0 = 1 on success. Prints msg_solar, 2n, msg_units only if not capped.
do_solar:
        # TODO
        li   $v0, 1
        jr   $ra

# do_dock: D n, adds 2n.
#   In:  $a0 = n
#   Out: $v0 = 1 on success. Prints msg_dock, 2n, msg_units only if not capped.
do_dock:
        # TODO
        li   $v0, 1
        jr   $ra
