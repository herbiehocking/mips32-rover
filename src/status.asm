# status.asm (Chen): extra, the rover status register and the I command.
# One word, packed with masks. I prints it in binary, then the decoded flags,
# then Luis's forecast. A tone plays when low-battery or offline turns on.

        .eqv FLAG_ONLINE 1
        .eqv FLAG_LOW    2
        .eqv FLAG_CAPPED 4
        .eqv FLAG_DOCKED 8
        .eqv FLAG_SOLAR  16

        .data
        .globl last_letter
status:       .word 0
last_letter:  .word 0          # latest successful command, so dock/solar survive a tick
msg_status:   .asciiz "Status: "
msg_flag_online: .asciiz "\nOnline: "
msg_low:      .asciiz "\nLow battery: "
msg_capped:   .asciiz "\nAt capacity: "
msg_docked:   .asciiz "\nDocked: "
msg_flag_solar: .asciiz "\nSolar aligned: "
msg_yes:      .asciiz "yes"
msg_no:       .asciiz "no"
msg_low_warn: .asciiz "Low battery: below 25% of capacity.\n"

        .text
        .globl do_info, flags_update

# do_info: I, print the status word and the flags, then forecast_print.
do_info:
        addiu $sp, $sp, -8
        sw    $ra, 4($sp)

        lw    $t0, extras_on
        beq   $t0, $zero, do_info_out

        la    $a0, msg_status
        jal   print_str
        lw    $a0, status
        li    $v0, 35
        syscall

        la    $a0, msg_flag_online
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_ONLINE
        jal   status_yesno

        la    $a0, msg_low
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_LOW
        jal   status_yesno

        la    $a0, msg_capped
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_CAPPED
        jal   status_yesno

        la    $a0, msg_docked
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_DOCKED
        jal   status_yesno

        la    $a0, msg_flag_solar
        jal   print_str
        lw    $a0, status
        andi  $a0, $a0, FLAG_SOLAR
        jal   status_yesno

        la    $a0, msg_newline
        jal   print_str
        jal   forecast_print

do_info_out:
        lw    $ra, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# status_yesno: print yes when $a0 is nonzero.
status_yesno:
        beq   $a0, $zero, status_yesno_no
        la    $a0, msg_yes
        j     status_yesno_print
status_yesno_no:
        la    $a0, msg_no
status_yesno_print:
        li    $v0, 4
        syscall
        jr    $ra

# flags_update: rebuild the status word from the rover and the last command.
#   Warns once when low battery turns on, and plays a tone when low or offline turns on.
flags_update:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)            # previous word
        sw    $s1, 4($sp)            # new word

        lw    $t0, extras_on
        beq   $t0, $zero, flags_out

        lw    $s0, status
        move  $s1, $zero

        lw    $t0, offline
        bne   $t0, $zero, flags_low
        ori   $s1, $s1, FLAG_ONLINE

flags_low:
        lw    $t0, charge
        lw    $t1, MBC
        addiu $t2, $t1, 3
        srl   $t2, $t2, 2           # charge < ceil(MBC / 4)
        sltu  $t3, $t0, $t2
        beq   $t3, $zero, flags_cap
        ori   $s1, $s1, FLAG_LOW

flags_cap:
        bne   $t0, $t1, flags_mode
        ori   $s1, $s1, FLAG_CAPPED

flags_mode:
        lw    $t4, last_letter
        li    $t5, 'S'
        bne   $t4, $t5, flags_dock
        ori   $s1, $s1, FLAG_SOLAR
        j     flags_store
flags_dock:
        li    $t5, 'D'
        bne   $t4, $t5, flags_store
        ori   $s1, $s1, FLAG_DOCKED

flags_store:
        sw    $s1, status

        andi  $t0, $s0, FLAG_LOW
        bne   $t0, $zero, flags_offline_tone
        andi  $t0, $s1, FLAG_LOW
        beq   $t0, $zero, flags_offline_tone
        la    $a0, msg_low_warn
        jal   print_str
        li    $v0, 31
        li    $a0, 67
        li    $a1, 400
        li    $a2, 12
        li    $a3, 100
        syscall

flags_offline_tone:
        andi  $t0, $s0, FLAG_ONLINE
        beq   $t0, $zero, flags_out
        andi  $t0, $s1, FLAG_ONLINE
        bne   $t0, $zero, flags_out
        li    $v0, 31
        li    $a0, 48
        li    $a1, 700
        li    $a2, 16
        li    $a3, 120
        syscall

flags_out:
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra
