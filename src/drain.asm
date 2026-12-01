# drain.asm (Chen): removing charge, going offline, and the T and R commands.

        .text
        .globl subtract_charge, do_traverse, do_reset

# subtract_charge: the only way the charge goes down.
#   In:  $a0 = amount
#   Out: $v0 = 1 if this made the rover offline (prints msg_err_offline), else 0
subtract_charge:
        # TODO
        li   $v0, 0
        jr   $ra

# do_traverse: T n, removes 3n.
#   In:  $a0 = n
#   Out: $v0 = 1 on success. Prints msg_traverse, 3n, msg_units only if still online.
do_traverse:
        # TODO
        li   $v0, 1
        jr   $ra

# do_reset: R, charge = IBC, back online, reset_skip = 1.
#   In:  nothing
#   Out: $v0 = 1 on success. Prints msg_reset.
do_reset:
        # TODO
        li   $v0, 1
        jr   $ra
