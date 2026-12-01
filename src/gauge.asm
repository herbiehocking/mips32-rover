# gauge.asm (Ellie): extra, the Mission Control gauge on the Bitmap Display.

        .text
        .globl gauge_update

# gauge_update: redraw the gauge for the current charge.
#   Called from extras_after_tick. Bitmap Display base 0x10040000 (heap).
gauge_update:
        # TODO
        jr   $ra
