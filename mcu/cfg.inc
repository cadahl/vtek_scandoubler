; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; CFG routines - SPI slave on PC0-PC3

.cseg
cfg_init:
    ldi	    reg_temp, PORTMUX_SPI0_ALT5_gc
    sts	    PORTMUX_SPIROUTEA, reg_temp
    ret

.equ CFG_OFFS_VCLIPT = 0
.equ CFG_OFFS_VCLIPB = 1

.dseg
cfg_ntsc:   .db 0, 0, 0, 0
cfg_pal:    .db 0, 0, 0, 0

