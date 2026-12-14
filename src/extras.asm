# extras.asm (Victoria): the X command that switches the extras on and off.

        .text
        .globl toggle_extras

# toggle_extras: flip extras_on, print msg_extras_on or msg_extras_off.
#   Extras start off. Turning them on records the charge at that moment,
#   so the mission report has a starting low/high.
toggle_extras:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        lw    $t0, extras_on
        xori  $t0, $t0, 1
        sw    $t0, extras_on
        beq   $t0, $zero, toggle_extras_off

        jal   report_span
        jal   flags_update           # I can arrive before the first tick
        la    $a0, msg_extras_on
        j     toggle_extras_print

toggle_extras_off:
        la    $a0, msg_extras_off

toggle_extras_print:
        jal   print_str

        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra
