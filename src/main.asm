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
        addiu $sp, $sp, -20         # frame: $ra, $fp, $s0, $s1, $s2
        sw    $ra, 16($sp)
        sw    $fp, 12($sp)
        sw    $s0, 8($sp)           # command letter
        sw    $s1, 4($sp)           # n
        sw    $s2, 0($sp)           # charge before the command
        addiu $fp, $sp, 16          # $fp marks the top of this frame
        move  $s0, $a0
        move  $s1, $a1

        # Offline rejection takes precedence over syntax errors.

        lw    $t0, offline
        beq   $t0, $zero, dispatch_online
        li    $t1, 'R'
        beq   $s0, $t1, dispatch_reset
        li    $t1, 'Q'
        beq   $s0, $t1, dispatch_quit
        la    $a0, msg_err_rejected
        jal   print_str
        j     dispatch_zero

dispatch_online:
        li    $t1, 'C'
        beq   $s0, $t1, dispatch_recharge
        li    $t1, 'S'
        beq   $s0, $t1, dispatch_solar
        li    $t1, 'D'
        beq   $s0, $t1, dispatch_dock
        li    $t1, 'T'
        beq   $s0, $t1, dispatch_traverse
        li    $t1, 'R'
        beq   $s0, $t1, dispatch_reset
        li    $t1, 'Q'
        beq   $s0, $t1, dispatch_quit
        li    $t1, 'X'
        beq   $s0, $t1, dispatch_extras
        li    $t1, 'I'
        beq   $s0, $t1, dispatch_info

dispatch_invalid:
        la    $a0, msg_err_invalid
        jal   print_str
        j     dispatch_zero

dispatch_recharge:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_recharge
        j     dispatch_result
dispatch_solar:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_solar
        j     dispatch_result
dispatch_dock:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_dock
        j     dispatch_result
dispatch_traverse:
        lw    $s2, charge
        move  $a0, $s1
        jal   do_traverse
        j     dispatch_result
dispatch_reset:
        lw    $s2, charge
        jal   do_reset
        j     dispatch_result

# $v0 = 1 means the command ran (a capped charge or going offline still counts).
# Record the actual change in charge, not the requested amount.
dispatch_result:
        beq   $v0, $zero, dispatch_zero
        lw    $t0, charge
        subu  $a1, $t0, $s2
        move  $a0, $s0
        jal   record_event
dispatch_zero:
        move  $v0, $zero
        j     dispatch_done

dispatch_extras:
        jal   toggle_extras
        j     dispatch_zero

dispatch_info:
        lw    $t0, extras_on
        beq   $t0, $zero, dispatch_invalid
        jal   do_info
        j     dispatch_zero

dispatch_quit:
        jal   report_print            # returns at once when extras are off
        la    $a0, msg_quit
        jal   print_str
        li    $v0, 1

dispatch_done:
        lw    $s2, 0($sp)
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $fp, 12($sp)
        lw    $ra, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

# tick: one second has passed.
#   In:  nothing
#   Out: nothing. Drains PDR unless offline or in a reset second, prints the
#        telemetry line, runs the extras, then reprints the prompt.
tick:
        addiu $sp, $sp, -16         # frame: $ra, $fp, $s0, $s1
        sw    $ra, 12($sp)
        sw    $fp, 8($sp)
        sw    $s0, 4($sp)           # charge before the drain
        sw    $s1, 0($sp)           # units removed this second
        addiu $fp, $sp, 12          # $fp marks the top of this frame

        lw    $t0, elapsed
        addiu $t0, $t0, 1
        sw    $t0, elapsed

        move  $s1, $zero            # units actually removed this second
        lw    $t0, offline
        bne   $t0, $zero, tick_after_drain
        lw    $t0, reset_skip
        bne   $t0, $zero, tick_after_drain

        lw    $s0, charge
        lw    $a0, PDR
        jal   subtract_charge
        lw    $t0, charge
        subu  $s1, $s0, $t0

tick_after_drain:
        sw    $zero, reset_skip
        jal   print_telemetry
        move  $a0, $s1
        jal   extras_after_tick
        sw    $zero, extra_drain     # forecast has already added this second's traverse
        jal   event_loop_prompt      # always last, including when extras are on
        lw    $s1, 0($sp)
        lw    $s0, 4($sp)
        lw    $fp, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# record_event: extras hook after a command that ran.
#   In:  $a0 = command letter, $a1 = change in charge
#   Out: nothing. Always stores the letter in last_letter, so the status flags
#        are right when extras are switched on; the rest returns at once when
#        extras_on is 0.
#   Calls: Victoria's report_command, Chen's flags_update
record_event:
        addiu $sp, $sp, -8          # frame: $ra, $fp
        sw    $ra, 4($sp)
        sw    $fp, 0($sp)
        addiu $fp, $sp, 4           # $fp marks the top of this frame
        sw    $a0, last_letter
        lw    $t0, extras_on
        beq   $t0, $zero, record_event_out
        jal   report_command

        jal   flags_update
record_event_out:
        lw    $fp, 0($sp)
        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# extras_after_tick: extras hook at the end of every tick.
#   In:  $a0 = drain this second
#   Out: nothing. Returns at once when extras_on is 0.
#   Calls: gauge_update, forecast_update, flags_update, report_update
extras_after_tick:
        addiu $sp, $sp, -12         # frame: $ra, $fp, drain this second
        sw    $ra, 8($sp)
        sw    $fp, 4($sp)
        sw    $a0, 0($sp)           # kept for forecast_update and report_update
        addiu $fp, $sp, 8           # $fp marks the top of this frame
        lw    $t0, extras_on
        beq   $t0, $zero, extras_after_tick_out
        jal   gauge_update
        lw    $a0, 0($sp)
        jal   forecast_update
        jal   flags_update
        lw    $a0, 0($sp)
        jal   report_update
extras_after_tick_out:
        lw    $fp, 4($sp)
        lw    $ra, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra
