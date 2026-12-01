# data.asm (Herbie): shared state and every message, used by all modules.
# Never retype a message: load its label (la $a0, msg_x). Text is copied exactly from the brief.
# Complete lines end with \n; parts that continue on the same line do not.

        .data

# ---------- Shared state (docs/architecture.md, Shared state) ----------
        .globl charge, IBC, PDR, MBC, elapsed, offline, reset_skip, extras_on, command_buffer
charge:         .word 0         # current charge, always 0 to MBC; only add_charge/subtract_charge change it
IBC:            .word 5         # initial battery charge (restored by R)
PDR:            .word 1         # power drain rate, units per second
MBC:            .word 15        # maximum battery capacity
elapsed:        .word 0         # seconds since telemetry began
offline:        .word 0         # 1 when offline, else 0
reset_skip:     .word 0         # 1 if R was used this second (skip that drain)
extras_on:      .word 0         # 1 when extras are switched on with X
command_buffer: .space 64       # typed line, null-terminated, no newline

# ---------- Messages (docs/architecture.md, Messages) ----------
        .globl msg_banner, msg_ask_pdr, msg_ask_mbc, msg_ask_ibc
        .globl msg_cfg_pdr, msg_cfg_mbc, msg_cfg_ibc, msg_online
        .globl msg_prompt, msg_t_open, msg_colon, msg_t_charge, msg_slash, msg_offline_tag
        .globl msg_recharge, msg_solar, msg_dock, msg_traverse, msg_units
        .globl msg_err_cap, msg_err_offline, msg_err_rejected, msg_err_invalid
        .globl msg_reset, msg_quit, msg_extras_on, msg_extras_off, msg_newline

# Ellie: startup
msg_banner:       .asciiz "=== ROVER POWER CONTROLLER v1.0 ===\n"
msg_ask_pdr:      .asciiz "Enter power drain rate PDR (units/sec) [default 1]: "
msg_ask_mbc:      .asciiz "Enter maximum battery capacity MBC [default 15]: "
msg_ask_ibc:      .asciiz "Enter initial battery charge IBC [default 5]: "
msg_cfg_pdr:      .asciiz "\nConfiguration accepted. PDR = "    # leading \n gives the blank line
msg_cfg_mbc:      .asciiz ", MBC = "
msg_cfg_ibc:      .asciiz ", IBC = "                            # then the IBC value, then msg_newline
msg_online:       .asciiz "Rover online. Beginning telemetry.\n"

# Jin: prompt and telemetry ([t=mm:ss] Charge: c/MBC)
msg_prompt:       .asciiz "Command (C n | S n | D n | T n | R | Q): "
msg_t_open:       .asciiz "[t="
msg_colon:        .asciiz ":"
msg_t_charge:     .asciiz "] Charge: "
msg_slash:        .asciiz "/"
msg_offline_tag:  .asciiz "  -- ROVER OFFLINE --\n"             # two leading spaces; ends the line

# Luis: charging confirmations (then n, then msg_units)
msg_recharge:     .asciiz "Recharge accepted: +"
msg_solar:        .asciiz "Solar array aligned: +"
msg_dock:         .asciiz "Docked at charging station: +"
msg_err_cap:      .asciiz "Error, maximum battery capacity reached! Capped to the Max.\n"

# Chen: traverse, offline and reset
msg_traverse:     .asciiz "Traverse executed: -"
msg_err_offline:  .asciiz "Error, charge level equal to or less than 0. Rover is offline!\n"
msg_reset:        .asciiz "Systems reset. Rover back online.\n"

# Luis and Chen: ends every confirmation
msg_units:        .asciiz " units.\n"

# Herbie: dispatch and quit
msg_err_rejected: .asciiz "Rover is offline. Perform a reset (R) to continue.\n"
msg_err_invalid:  .asciiz "Invalid command. Use C n | S n | D n | T n | R | Q.\nn should be positive\n"
msg_quit:         .asciiz "Telemetry link closed. Mission session ended.\n"

# Victoria: extras switch
msg_extras_on:    .asciiz "Extras enabled.\n"
msg_extras_off:   .asciiz "Extras disabled.\n"

# Anyone: ends a line that finishes with a number
msg_newline:      .asciiz "\n"
