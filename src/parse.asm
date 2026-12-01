# parse.asm (Luis): turn the typed line into a command.

        .text
        .globl parse_command

# parse_command
#   In:  $a0 = address of the line (command_buffer: null-terminated, no newline)
#   Out: $v0 = command letter (C S D T R Q I X), or 0 if invalid
#        $v1 = n for C, S, D and T (a positive integer)
#   R, Q, I and X stand alone; anything extra is invalid.
parse_command:
        # TODO
        li   $v0, 0
        li   $v1, 0
        jr   $ra
