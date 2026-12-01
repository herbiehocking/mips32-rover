# report.asm (Victoria): extra, the mission report printed on Q.

        .text
        .globl report_update, report_print

# report_update: track min/max charge and time spent offline.
#   In:  $a0 = drain this second. Called from extras_after_tick.
report_update:
        # TODO
        jr   $ra

# report_print: print the mission report, including forecast_print.
#   Called from do_quit when extras_on is 1.
report_print:
        # TODO
        jr   $ra
