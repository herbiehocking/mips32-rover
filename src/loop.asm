# loop.asm (Jin): the event loop (keyboard and clock) and the telemetry line.

        .text
        .globl event_loop, print_telemetry

# event_loop: run until Q.
#   Polls the MMIO keyboard (0xFFFF0000 / 0xFFFF0004), echoes typed characters,
#   and on Enter stores the line in command_buffer, calls parse_command then dispatch.
#   Calls tick once per second (syscall 30), catching up on any missed seconds.
#   Returns when dispatch gives $v0 = 1.
#   Start with a simple blocking version (syscall 8) so everyone can test early.
event_loop:
        # TODO
        jr   $ra

# print_telemetry: [t=mm:ss] Charge: c/MBC, plus msg_offline_tag when offline,
#   then reprint msg_prompt and anything already typed.
print_telemetry:
        # TODO
        jr   $ra
