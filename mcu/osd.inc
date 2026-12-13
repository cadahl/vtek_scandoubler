; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; OSD routines

#ifdef ENABLE_OSD1
    .cseg
osd1_init:
    ; Clobbers:
    ;	reg_temp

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

    ldi     YL, low(PM(hello_msg))
    ldi     YH, high(PM(hello_msg))
    rcall   osd_print_str

    ret


hello_msg:
    .db      "HELLO OFFICIAL COMMODORE AMIGA DISCORD",0,0

osd_print_str:
    ; Inputs:
    ;   Y   Pointer to string
    ; Clobbers:
    ;   XL, XH
    ldi     XL, low(osd_screen_chars)
    ldi     XH, high(osd_screen_chars)
osd_print_str_loop:
    ld      reg_temp, Y+
    tst     reg_temp
    breq    osd_print_str_end
    st      X+, reg_temp
    rjmp    osd_print_str_loop
osd_print_str_end:
    ret

.equ OSD_LINE_CYCLES = 527+18
.macro osd_line
    ldi     XH, high(osd_screen_chars)  ; (1c) High byte of screen chars.
    ldi     YH, high(osd_screen_attrs)  ; (1c) High byte of screen attribs.
    mov     XL, reg_line_l              ; (1c) YYYYyyyy
    andi    XL, 0xF0                    ; (1c) Mask out the lower 4 bits, the font is 16 pixels tall.
    lsl     XL                          ; (1c) YYY00000 (note: high Y bit in carry flag, added to XH next)
    adc     XH, reg_zero                ; (1c) X now points to the start of the correct line.
    mov     YL, XL                      ; (1c) We will use the same low byte offset into the attribute table.

    ldi     ZH, high(PM(font))          ; (1c) High byte of address to font. This has ZEROES in the low nibble.
    mov     reg_temp, reg_line_l        ; (1c) Inject the low nibble from the read line counter.
    andi    reg_temp, 0x0F              ; (1c)
    or      ZH, reg_temp                ; (1c) ZH now points to the correct line of the font. ZL selects glyph.

    sts     USART0_TXDATAL, reg_zero
    ldi     reg_temp2, 32               ; (1c)
charloop:
    ld      ZL, X+                      ; (2c) Load character.
    ld	    reg_temp3, Y+               ; (2c) Load attribute.
    ld      reg_temp, Z                 ; (3c) Look up 8-pixel font line.
    nop
;    eor	    reg_temp, reg_temp3         ; (1c) Apply attribute (inversion mask).
    cbi     VPORTD_OUT, PORTD_FMEM_OE_PIN   ; (1c) Turn off FMEM output.
    sbi     VPORTA_DIR, PORTA_OSD1_PIN
    sts     USART0_TXDATAL, reg_temp    ; (2c) Clock out these pixels with MSPI.
    nop                                 ; (1c)
    dec     reg_temp2                   ; (1c)
    brne    charloop                    ; (2c)
    wait    18
    cbi     VPORTA_DIR, PORTA_OSD1_PIN
    sbi     VPORTD_OUT, PORTD_FMEM_OE_PIN

.endm


    .dseg
osd_screen_prealign:
    .org (osd_screen_prealign + 255) & 0xFFFF00
osd_screen_chars:
    .db "HELLO OFFICIAL COMMODORE AMIGA DISCORD  "
    .byte   32*16               ; Must be aligned to 256 bytes
osd_screen_attrs:
    .byte   32*16

#endif
