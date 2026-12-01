# forecast.asm (Luis): extra, the power forecast (time until empty).

        .text
        .globl forecast_update, forecast_print

# forecast_update: update the running average drain.
#   In:  $a0 = drain this second. Called from extras_after_tick.
forecast_update:
        # TODO
        jr   $ra

# forecast_print: print the time to empty.
#   Called from do_info and report_print.
forecast_print:
        # TODO
        jr   $ra
