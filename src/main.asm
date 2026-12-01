# main.asm (Herbie): entry point, command dispatch, the one-second tick and the extras hooks.
# Run with Settings > Assemble all files in directory, and
# Settings > Initialize Program Counter to global 'main' if defined.

        .text
        .globl main, dispatch, tick, record_event, extras_after_tick

main:
        jal  config_read            # Ellie: stores PDR, MBC, IBC and prints the summary
        lw   $t0, IBC
        sw   $t0, charge            # charge = IBC
        sw   $zero, offline         # start online
        jal  event_loop             # Jin: returns once Q has been handled
        li   $v0, 10                # exit
        syscall

# dispatch: run one parsed command.
#   In:  $a0 = command letter (0 if invalid), $a1 = n
#   Out: $v0 = 1 if the program should quit, else 0
dispatch:
        # TODO: save $ra (this procedure calls jal)
        # TODO: offline and not R or Q -> print msg_err_rejected
        # TODO: C n -> do_recharge, S n -> do_solar, D n -> do_dock, T n -> do_traverse, R -> do_reset
        # TODO: Q -> do_quit (report_print if extras on, msg_quit), return $v0 = 1
        # TODO: X -> toggle_extras; I -> do_info only when extras_on, otherwise invalid
        # TODO: invalid -> print msg_err_invalid
        # TODO: success and extras_on -> record_event
        li   $v0, 0
        jr   $ra

# tick: one second has passed.
#   In:  nothing
#   Out: nothing
tick:
        # TODO: save $ra
        # TODO: elapsed + 1
        # TODO: online and reset_skip == 0 -> subtract_charge($a0 = PDR)
        # TODO: reset_skip = 0
        # TODO: print_telemetry (Jin reprints the prompt)
        # TODO: extras_after_tick($a0 = drain this second)
        jr   $ra

# record_event: extras hook after a successful command.
#   In:  $a0 = command letter, $a1 = change in charge
#   Out: nothing. Returns at once when extras_on is 0.
#   Calls: Victoria's counters, Chen's flags_update
record_event:
        # TODO
        jr   $ra

# extras_after_tick: extras hook at the end of every tick.
#   In:  $a0 = drain this second
#   Out: nothing. Returns at once when extras_on is 0.
#   Calls: gauge_update, forecast_update, flags_update, report_update
extras_after_tick:
        # TODO
        jr   $ra
