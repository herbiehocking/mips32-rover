# status.asm (Chen): extra, the rover status register and the I command.

        .text
        .globl do_info, flags_update

# do_info: I, print the status output, then forecast_print.
#   Called from dispatch only when extras_on is 1.
do_info:
        # TODO
        jr   $ra

# flags_update: update the status flags and the low-battery warning (audio alert, syscall 31).
#   Called from record_event and extras_after_tick.
flags_update:
        # TODO
        jr   $ra
