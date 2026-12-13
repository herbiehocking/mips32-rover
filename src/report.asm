# report.asm (Victoria): the mission report printed on Q when extras are on.
# Counters for C S D T R, energy gained and spent, lowest and highest charge,
# seconds offline, then Luis's forecast_print.
# Everything here returns at once while extras_on is 0.

        .data
event_counts:     .word 0, 0, 0, 0, 0     # C, S, D, T, R
energy_gained:    .word 0
energy_spent:     .word 0
min_charge:       .word 0
max_charge:       .word 0
offline_seconds:  .word 0
report_ready:     .word 0                 # 0 until the first charge sample

report_labels:    .word msg_report_c, msg_report_s, msg_report_d, msg_report_t, msg_report_r

msg_report_banner:  .asciiz "=== MISSION REPORT ===\n"
msg_report_c:       .asciiz "Commands: C "
msg_report_s:       .asciiz "  S "
msg_report_d:       .asciiz "  D "
msg_report_t:       .asciiz "  T "
msg_report_r:       .asciiz "  R "
msg_report_gained:  .asciiz "\nEnergy gained: "
msg_report_spent:   .asciiz "\nEnergy spent: "
msg_report_low:     .asciiz "\nLowest charge: "
msg_report_high:    .asciiz "\nHighest charge: "
msg_report_offline: .asciiz "\nSeconds offline: "
msg_report_units:   .asciiz " units"

        .text
        .globl report_update, report_print, report_command, report_span

# report_command: count one successful command and the energy it moved.
#   In:  $a0 = command letter, $a1 = signed change in charge (after - before)
#   Called from record_event. R is counted and does not change the energy totals.
report_command:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, 8($sp)
        sw    $a1, 4($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_command_out

        lw    $a0, 8($sp)
        li    $t1, 'C'
        beq   $a0, $t1, report_command_c
        li    $t1, 'S'
        beq   $a0, $t1, report_command_s
        li    $t1, 'D'
        beq   $a0, $t1, report_command_d
        li    $t1, 'T'
        beq   $a0, $t1, report_command_t
        li    $t1, 'R'
        beq   $a0, $t1, report_command_r
        j     report_command_out

report_command_c:
        li    $a0, 0
        j     report_command_tally
report_command_s:
        li    $a0, 1
        j     report_command_tally
report_command_d:
        li    $a0, 2
        j     report_command_tally
report_command_t:
        li    $a0, 3
        j     report_command_tally
report_command_r:
        li    $a0, 4

report_command_tally:
        jal   count_event

        lw    $t0, 8($sp)               # letter
        lw    $t1, 4($sp)               # signed change
        li    $t2, 'R'
        beq   $t0, $t2, report_command_span
        li    $t2, 'T'
        beq   $t0, $t2, report_command_spent
        blez  $t1, report_command_span
        lw    $t3, energy_gained
        addu  $t3, $t3, $t1
        sw    $t3, energy_gained
        j     report_command_span

report_command_spent:
        move  $t2, $t1
        bgez  $t2, report_command_add_spent
        subu  $t2, $zero, $t2           # traverse passes a negative change
report_command_add_spent:
        lw    $t3, energy_spent
        addu  $t3, $t3, $t2
        sw    $t3, energy_spent

report_command_span:
        jal   report_span

report_command_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# count_event: add 1 to event_counts[$a0], index 0..4.
count_event:
        sll   $t0, $a0, 2
        la    $t1, event_counts
        addu  $t1, $t1, $t0
        lw    $t2, 0($t1)
        addiu $t2, $t2, 1
        sw    $t2, 0($t1)
        jr    $ra

# report_span: fold the current charge into the lowest/highest sample.
report_span:
        lw    $t0, charge
        lw    $t1, report_ready
        beq   $t1, $zero, report_span_seed
        lw    $t2, min_charge
        bge   $t0, $t2, report_span_high
        sw    $t0, min_charge
report_span_high:
        lw    $t2, max_charge
        ble   $t0, $t2, report_span_out
        sw    $t0, max_charge
        j     report_span_out
report_span_seed:
        li    $t1, 1
        sw    $t1, report_ready
        sw    $t0, min_charge
        sw    $t0, max_charge
report_span_out:
        jr    $ra

# report_update: one second has been applied.
#   In:  $a0 = units actually removed this second (0 if drain was skipped)
report_update:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $a0, 8($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_update_out

        jal   report_span

        lw    $a0, 8($sp)
        blez  $a0, report_update_offline
        lw    $t1, energy_spent
        addu  $t1, $t1, $a0
        sw    $t1, energy_spent

report_update_offline:
        lw    $t0, offline
        beq   $t0, $zero, report_update_out
        lw    $t1, offline_seconds
        addiu $t1, $t1, 1
        sw    $t1, offline_seconds

report_update_out:
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# report_print: print the report, then Luis's forecast.
#   Called on Q. Returns at once when extras are off, so the sample output stays exact.
report_print:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, report_print_out

        jal   report_span
        la    $a0, msg_report_banner
        jal   print_str

        move  $s0, $zero
report_print_loop:
        slti  $t0, $s0, 5
        beq   $t0, $zero, report_print_stats
        sll   $t1, $s0, 2
        la    $t2, report_labels
        addu  $t2, $t2, $t1
        lw    $a0, 0($t2)
        jal   print_str
        sll   $t1, $s0, 2
        la    $t2, event_counts
        addu  $t2, $t2, $t1
        lw    $a0, 0($t2)
        jal   print_int
        addiu $s0, $s0, 1
        j     report_print_loop

report_print_stats:
        la    $a0, msg_report_gained
        jal   print_str
        lw    $a0, energy_gained
        jal   print_int
        la    $a0, msg_report_units
        jal   print_str

        la    $a0, msg_report_spent
        jal   print_str
        lw    $a0, energy_spent
        jal   print_int
        la    $a0, msg_report_units
        jal   print_str

        la    $a0, msg_report_low
        jal   print_str
        lw    $a0, min_charge
        jal   print_int

        la    $a0, msg_report_high
        jal   print_str
        lw    $a0, max_charge
        jal   print_int

        la    $a0, msg_report_offline
        jal   print_str
        lw    $a0, offline_seconds
        jal   print_int

        la    $a0, msg_newline
        jal   print_str
        jal   forecast_print

report_print_out:
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra
