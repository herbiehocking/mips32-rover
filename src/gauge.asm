# gauge.asm (Ellie): extra, the Mission Control gauge on the Bitmap Display.
# Tools > Bitmap Display: unit 8x8, display 256x64, base 0x10040000, then Connect.
# That is 32 columns by 8 rows. A text bar and a one-decimal percentage are
# printed as well, so the reading is still there with the display disconnected.

        .data
msg_gauge_open: .asciiz "Gauge: ["
msg_gauge_mid:  .asciiz "] "
msg_gauge_dot:  .asciiz "."
msg_gauge_pct:  .asciiz "%\n"

        .text
        .globl gauge_update

# gauge_update: redraw the bar for the current charge.
gauge_update:
        addiu $sp, $sp, -24
        sw    $ra, 20($sp)
        sw    $s0, 16($sp)           # column or text index
        sw    $s1, 12($sp)           # bar length in columns
        sw    $s2, 8($sp)            # colour
        sw    $s3, 4($sp)            # row

        lw    $t0, extras_on
        beq   $t0, $zero, gauge_out
        lw    $t1, MBC
        beq   $t1, $zero, gauge_out

        lw    $t0, charge
        addiu $t2, $t1, 3           # ceil(MBC / 4) fits after unsigned shift
        srl   $t2, $t2, 2
        sltu  $t3, $t0, $t2
        bne   $t3, $zero, gauge_red
        addiu $t2, $t1, 1
        srl   $t2, $t2, 1           # ceil(MBC / 2)
        sltu  $t3, $t0, $t2
        bne   $t3, $zero, gauge_amber
        li    $s2, 0x0000FF00
        j     gauge_length
gauge_red:
        li    $s2, 0x00FF0000
        j     gauge_length
gauge_amber:
        li    $s2, 0x00FFBF00

gauge_length:
        li    $a0, 32
        jal   gauge_scaled
        move  $s1, $v0

        move  $s3, $zero
gauge_row:
        slti  $t0, $s3, 8
        beq   $t0, $zero, gauge_text
        move  $s0, $zero
gauge_col:
        slti  $t0, $s0, 32
        beq   $t0, $zero, gauge_next_row
        move  $a0, $s0
        move  $a1, $s3
        li    $a2, 0x00101820        # empty cell
        slt   $t0, $s0, $s1
        beq   $t0, $zero, gauge_paint
        move  $a2, $s2
gauge_paint:
        jal   gauge_pixel
        addiu $s0, $s0, 1
        j     gauge_col
gauge_next_row:
        addiu $s3, $s3, 1
        j     gauge_row

gauge_text:
        la    $a0, msg_gauge_open
        jal   print_str
        li    $a0, 1000
        jal   gauge_scaled
        sw    $v0, 0($sp)            # tenths of a percent
        li    $t2, 100
        divu  $v0, $t2
        mflo  $s0                    # filled text marks
        move  $s3, $zero
gauge_mark:
        slti  $t0, $s3, 10
        beq   $t0, $zero, gauge_percent
        li    $a0, '-'
        slt   $t0, $s3, $s0
        beq   $t0, $zero, gauge_mark_ch
        li    $a0, '#'
gauge_mark_ch:
        li    $v0, 11
        syscall
        addiu $s3, $s3, 1
        j     gauge_mark

gauge_percent:
        la    $a0, msg_gauge_mid
        jal   print_str
        lw    $t2, 0($sp)
        li    $t3, 10
        divu  $t2, $t3
        mflo  $a0
        mfhi  $s0                    # one decimal digit
        jal   print_int
        la    $a0, msg_gauge_dot
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, msg_gauge_pct
        jal   print_str
        li    $t0, 1
        sw    $t0, event_loop_bol    # the line is finished, so the next tick does not add a blank line

gauge_out:
        lw    $s3, 4($sp)
        lw    $s2, 8($sp)
        lw    $s1, 12($sp)
        lw    $s0, 16($sp)
        lw    $ra, 20($sp)
        addiu $sp, $sp, 24
        jr    $ra

# Return floor(charge * scale / MBC) in $v0 for scale $a0 = 32 or 1000.
# Start with the high word as remainder. Feed in the low word one bit
# at a time. Since remainder < MBC <= INT_MAX, doubling fits unsigned.
gauge_scaled:
        lw    $t0, charge
        lw    $t1, MBC
        multu $t0, $a0
        mfhi  $t2
        mflo  $v0
        li    $t3, 32
gauge_div_bit:
        srl   $t4, $v0, 31
        sll   $t2, $t2, 1
        or    $t2, $t2, $t4
        sll   $v0, $v0, 1
        sltu  $t4, $t2, $t1
        bnez  $t4, gauge_next_bit
        subu  $t2, $t2, $t1
        ori   $v0, $v0, 1
gauge_next_bit:
        addiu $t3, $t3, -1
        bnez  $t3, gauge_div_bit
        jr    $ra

# gauge_pixel: store one unit. $a0 = column, $a1 = row, $a2 = colour 0x00RRGGBB.
gauge_pixel:
        li    $t0, 32
        mul   $t1, $a1, $t0
        addu  $t1, $t1, $a0
        sll   $t1, $t1, 2
        li    $t2, 0x10040000
        addu  $t1, $t1, $t2
        sw    $a2, 0($t1)
        jr    $ra
