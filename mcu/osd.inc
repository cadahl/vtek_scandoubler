; --------------------
;   VTek ScanDoubler
;    MAIN FIRMWARE
;  (c)2026 Carl Ådahl
; --------------------
; OSD routines

.equ OSD_OFFSET_X               = 128   ; Offset of OSD from the right border.
.equ OSD_TOP_LINE               = 96    ; Starting line of OSD
.equ OSD_BOTTOM_LINE            = 144   ; Ending line of OSD

#ifdef ENABLE_OSD1
    .cseg
osd1_init:
    ; Clobbers:
    ;	reg_temp, XL, XH, YL, YH

    ldi     reg_temp, PORTMUX_USART0_ALT1_gc    ; We want MOSI at PA4.
    sts     PORTMUX_USARTROUTEA, reg_temp

    ldi     reg_temp, 64
    sts     USART0_BAUDL, reg_temp              ; CLK_PER/2 for 14MHz pixel clock.
    sts     USART0_BAUDH, reg_zero

    ldi     reg_temp, USART_CMODE_MSPI_gc       ; USART in MSPI mode.
    sts     USART0_CTRLC, reg_temp

    ldi     reg_temp, USART_TXEN_bm
    sts     USART0_CTRLB, reg_temp

    ldi     XL, low(osd_screen_chars)
    ldi     XH, high(osd_screen_chars)
    ldi     reg_temp2, 16
yloop:
    ldi     reg_temp, 32
xloop:
    st      X+, reg_zero
    dec     reg_temp
    brne    xloop
    dec     reg_temp2
    brne    yloop

    ldi     XL, low(6 * 32)
    ldi     XH, high(6 * 32)
    ldi     YL, low(PM(hello_pre_msg))
    ldi     YH, high(PM(hello_pre_msg))
    rcall   osd_print_str

    ldi     XL, low(7 * 32)
    ldi     XH, high(7 * 32)
    ldi     YL, low(PM(hello_msg))
    ldi     YH, high(PM(hello_msg))
    rcall   osd_print_str

    ldi     XL, low(8 * 32)
    ldi     XH, high(8 * 32)
    ldi     YL, low(PM(hello_post_msg))
    ldi     YH, high(PM(hello_post_msg))
    rcall   osd_print_str

    ret

hello_msg:
    .db      0xBA, " ONSCREEN DISPLAY ",0xBA,0,0
hello_pre_msg:
    .db      0xC9,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xBB, 0,0
hello_post_msg:
    .db      0xC8,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xCD,0xBC, 0,0

osd_print_str:
    ; Inputs:
    ;   X   location
    ;   Y   Pointer to string
    ; Clobbers:
    ;   XL, XH
    subi    XL, low(-osd_screen_chars)
    sbci    XH, high(-osd_screen_chars)
osd_print_str_loop:
    ld      reg_temp, Y+
    tst     reg_temp
    breq    osd_print_str_end
    st      X+, reg_temp
    rjmp    osd_print_str_loop
osd_print_str_end:
    ret

.equ OSD_LINE_CYCLES = RCALL_CYCLES + 2 + 2 + 2 + 12 + 20 * 16 - 1 + 26 + RET_CYCLES
osd_line:
    ; Clobbers:
    ;   reg_temp, reg_temp2, XL, XH, YL, YH
    cpi     reg_line_l, OSD_TOP_LINE        ; (1c)
    brlo    osd_line_skip_top               ; (2c/1c)
    cpi     reg_line_l, OSD_BOTTOM_LINE     ; (1c)
    brsh    osd_line_skip_bottom            ; (2c/1c)

    tst     reg_osd_timer                   ; (1c)
    breq    osd_line_skip_timer             ; (2c/1c)

    ldi     XH, high(osd_screen_chars)      ; (1c) High byte of screen chars.
    mov     XL, reg_line_l                  ; (1c) YYYYyyyy
    andi    XL, 0xF0                        ; (1c) Mask out the lower 4 bits, the font is 16 pixels tall.
    lsl     XL                              ; (1c) YYY00000 (note: high Y bit in carry flag, added to XH next)
    adc     XH, reg_zero                    ; (1c) X now points to the start of the correct line.

    ldi     YH, high(PM(font))              ; (1c) High byte of address to font. This has ZEROES in the low nibble.
    mov     reg_temp, reg_line_l            ; (1c) Inject the low nibble from the read line counter.
    andi    reg_temp, 0x0F                  ; (1c)
    or      YH, reg_temp                    ; (1c) YH now points to the correct line of the font. YL selects glyph.

    sts     USART0_TXDATAL, reg_zero        ; (2c)
    ldi     reg_temp2, 20                   ; (1c)

charloop:
    ld      YL, X+                          ; (2c) Load character.
    nop
    nop
    ld      reg_temp, Y                     ; (3c) Look up 8-pixel font line.
    nop
    sts     USART0_TXDATAL, reg_temp        ; (2c) Clock out these pixels with MSPI.
    nop                                     ; (1c)
    dec     reg_temp2                       ; (1c)
    cbi     VPORTD_OUT, PORTD_FMEM_OE_PIN   ; (1c) Turn off FMEM output.
    sbi     VPORTA_DIR, PORTA_OSD1_PIN      ; (1c)
    brne    charloop                        ; (2c/1c) Note: last iteration takes one cycle less.

    wait    18                              ; (18c)
    cbi     VPORTA_DIR, PORTA_OSD1_PIN      ; (1c)
    wait    6                               ; (4c)
    sbi     VPORTD_OUT, PORTD_FMEM_OE_PIN   ; (1c)
    ret
osd_line_skip_top:
    wait    OSD_LINE_CYCLES-RCALL_CYCLES-3-RET_CYCLES
    ret
osd_line_skip_bottom:
    wait    OSD_LINE_CYCLES-RCALL_CYCLES-2-3-RET_CYCLES
    ret
osd_line_skip_timer:
    wait    OSD_LINE_CYCLES-RCALL_CYCLES-2-2-3-RET_CYCLES
    ret

.equ OSD_UPDATE_FRAME_CYCLES = 3
.macro osd_update_frame
    cpse    reg_osd_timer, reg_zero         ; (1c/2c)
    dec     reg_osd_timer                   ; (1c)
    nop                                     ; (1c)
.endm

osd_show:
    ldi     reg_temp, 128                   ; (1c)
    mov     reg_osd_timer, reg_temp         ; (1c)
    ret

    .dseg
osd_timer:
    .db 255
osd_screen_prealign:
    .org (osd_screen_prealign + 255) & 0xFFFF00
osd_screen_chars:
    .byte   32*16               ; Must be aligned to 256 bytes
osd_screen_attrs:
    .byte   32*16

#endif
