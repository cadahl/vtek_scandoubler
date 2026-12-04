; -------------------------
;  VTek ScanDoubler Rev. 1
;     DUBLINA firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------

.nolist
.include "AVR32DD32def.inc"
.list

.include "helpers.inc"

#define DBG_TX_ENABLE
;#define ENABLE_OSD1

.equ NBR_MEASURE_FRAMES         = 16    ; Number of frames over which measurements must agree.

.equ NTSC_TOTAL_LINES           = 263
.equ NTSC_VBLANK_LINES          = 21

.equ PAL_TOTAL_LINES            = 312
.equ PAL_VBLANK_LINES           = 29

.def reg_zero                   = r0
.def reg_flags                  = r1
.def reg_dbg_tx_rp              = r2
.def reg_dbg_tx_wp              = r3
.def reg_fcount                 = r4
.def reg_A1                     = r5
.def reg_A2                     = r6
.def reg_A3                     = r7
.def reg_A4                     = r8
.def reg_A5                     = r9
.def reg_A6                     = r10
.def reg_A7                     = r11
.def reg_A8                     = r12
.def reg_A9                     = r13
.def reg_A10                    = r14
.def reg_A11                    = r15
.def reg_A12                    = r16
.def reg_lcount                 = r17
.def reg_line_l                 = r18
.def reg_line_h                 = r19
.def reg_temp                   = r20
.def reg_temp2                  = r21
.def reg_temp3                  = r22
.def reg_temp4                  = r23

.equ HSYNC_CLOCKS               = 17*8

DECLARE_PIN(PORTA, OSD2, 2)
DECLARE_PIN(PORTA, HSYNC_EXTRA, 3)
DECLARE_PIN(PORTA, OSD1, 4)

DECLARE_PIN(PORTC, CFG_MOSI, 0)
DECLARE_PIN(PORTC, CFG_MISO, 1)
DECLARE_PIN(PORTC, CFG_SCK, 2)
DECLARE_PIN(PORTC, CFG_nSS, 3)

DECLARE_PIN(PORTD, FMEM_OE, 1)
DECLARE_PIN(PORTD, FMEM_RE, 2)
DECLARE_PIN(PORTD, FMEM_RSTR, 3)
DECLARE_PIN(PORTD, FMEM_RSTW, 4)
DECLARE_PIN(PORTD, FMEM_WE, 5)
DECLARE_PIN(PORTD, FMEM_IE, 6)

DECLARE_PIN(PORTF, STRLONG, 0)
DECLARE_PIN(PORTF, STRHSTART, 1)
DECLARE_PIN(PORTF, STREQU, 2)
DECLARE_PIN(PORTF, STRVSTART, 3)
DECLARE_PIN(PORTF, CCK, 4)
DECLARE_PIN(PORTF, DBG_TX, 5)

DECLARE_FLAG(FLAG, WANT_OSD, 0)         ; User wants OSD.
DECLARE_FLAG(FLAG, WANT_BOB, 1)         ; User wants bob rather than weave.
DECLARE_FLAG(FLAG, WANT_BLANKER, 2)     ; User wants screen blanker.

.cseg
.org    0
    rjmp    reset

.org PORTF_PORT_vect
    cli
    sbi     VPORTF_INTFLAGS, PORTF_STRHSTART_PIN
    reti

.org    INT_VECTORS_SIZE

.include "cfg.inc"
.include "dbg_tx.inc"
.include "osd.inc"
.include "fmem.inc"
.include "strobes.inc"

reset:
    cli

    clr     reg_zero
    clr     reg_flags

    rcall   fmem_init

    ; HSYNC output (active high)
    ; --------------------------
    ldi     reg_temp, PORTA_HSYNC_EXTRA_BM
    sts     PORTA_OUTCLR, reg_temp
    sts     PORTA_DIRSET, reg_temp

    rcall   strobes_init

    ; Wait 1 uS
    wait    280

    ldi     reg_temp, CPU_CCP_IOREG_gc              ; CCP key, we want to change IO regs.

    ldi     reg_temp2, CLKCTRL_FRQRANGE_32M_gc | CLKCTRL_SELHF_EXTCLOCK_gc | CLKCTRL_ENABLE_bm
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_XOSCHFCTRLA, reg_temp2

    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_MCLKCTRLB, reg_zero             ; Turn off prescaler.

    ldi     reg_temp2, CLKCTRL_CLKSEL_EXTCLK_gc     ; Full value for CLKCTRL_MCLKCTRLA.
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_MCLKCTRLA, reg_temp2

clock_wait:
    lds     reg_temp2, CLKCTRL_MCLKSTATUS           ; Loop until main clock has switched over.
    sbrc    reg_temp2, CLKCTRL_SOSC_bp
    rjmp    clock_wait


    ldi     reg_temp4, 100
wait_100us_loop:
    wait    28
    dec     reg_temp4
    brne    wait_100us_loop
    rcall   fmem_power_on_reset

    rcall   sync_to_cck

    rcall   cfg_init

#ifdef DBG_TX_ENABLE
    rcall   dbg_tx_init
#endif

#ifdef ENABLE_OSD1
    rcall   osd1_init
#endif

; ------------------------------------------------
; MEASURE - DETERMINE PAL/NTSC and LACED/NON-LACED
; ------------------------------------------------
DECLARE_FLAG(MEASURE_FLAG, INITIALIZED, 0)
DECLARE_FLAG(MEASURE_FLAG, SAW_STREQU, 1)
DECLARE_FLAG(MEASURE_FLAG, SAW_STRLONG, 2)

measure:
#ifdef DBG_TX_ENABLE
    ldi     YL, low(PM(measure_msg))
    ldi     YH, high(PM(measure_msg))
    rcall   dbg_tx_push_str
    rcall   dbg_tx_flush
#endif

    clr     reg_temp3                               ; previous measurement
    ldi     reg_temp2, MEASURE_FLAG_INITIALIZED_BM  ; current measurement

    clr     reg_fcount

measure_frame:
    clr     reg_lcount                              ; Track nr of vblank lines * 2 for each frame.
    inc     reg_lcount

    ; Field 1
    strobes_wait_for_next_vstart
    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    in	    reg_temp4, VPORTF_IN       ; Read all the interrupt flags now.
    or      reg_temp, reg_temp4

    sbrc    reg_temp, PORTF_STREQU_PIN              ; STREQU is seen in LACED modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STREQU_BM   ; Make a note that we saw it.
    sbrc    reg_temp, PORTF_STRLONG_PIN             ; STRLONG is used in NTSC modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STRLONG_BM  ; Make a note that we saw it.

measure_blank_line_f1:
    strobes_wait_for_next_hstart
    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    in	    reg_temp4, VPORTF_IN       ; Read all the interrupt flags now.
    or      reg_temp, reg_temp4

    sbrc    reg_temp, PORTF_STREQU_PIN              ; STREQU is seen in LACED modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STREQU_BM   ; Make a note that we saw it.
    sbrc    reg_temp, PORTF_STRLONG_PIN             ; STRLONG is used in NTSC modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STRLONG_BM  ; Make a note that we saw it.
    sbrs    reg_temp, PORTF_STRVSTART_PIN           ; either STRVBL or STRLONG (merged in the GAL).
    rjmp    measure_blank_line_end_f1               ; exit if we aren't in vblank
    inc     reg_lcount                              ; Count the number of lines we spend in VBLANK.
    rjmp    measure_blank_line_f1
measure_blank_line_end_f1:

    ; Field 2
    strobes_wait_for_next_vstart
    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    in	    reg_temp4, VPORTF_IN       ; Read all the interrupt flags now.
    or      reg_temp, reg_temp4

    sbrc    reg_temp, PORTF_STREQU_PIN              ; STREQU is seen in LACED modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STREQU_BM   ; Make a note that we saw it.
    sbrc    reg_temp, PORTF_STRLONG_PIN             ; STRLONG is used in NTSC modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STRLONG_BM  ; Make a note that we saw it.

measure_blank_line_f2:
    strobes_wait_for_next_hstart
    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    nop
    nop
    nop

    nop
    in	    reg_temp4, VPORTF_IN       ; Read all the interrupt flags now.
    or      reg_temp, reg_temp4

    sbrc    reg_temp, PORTF_STREQU_PIN              ; STREQU is seen in LACED modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STREQU_BM   ; Make a note that we saw it.
    sbrc    reg_temp, PORTF_STRLONG_PIN             ; STRLONG is used in NTSC modes.
    ori     reg_temp2, MEASURE_FLAG_SAW_STRLONG_BM  ; Make a note that we saw it.
    sbrs    reg_temp, PORTF_STRVSTART_PIN           ; either STRVBL or STRLONG (merged in the GAL).
    rjmp    measure_blank_line_end_f2               ; exit if we aren't in vblank
    inc     reg_lcount                              ; Count the number of lines we spend in VBLANK.
    rjmp    measure_blank_line_f2
measure_blank_line_end_f2:

    ; Evaluate flags from measured frame.
    sbrs    reg_temp3, MEASURE_FLAG_INITIALIZED_BIT ; If it's the first frame, don't compare measurements yet.
    rjmp    measure_skip_equality_check
    cpse    reg_temp3, reg_temp2                    ; If this measurement == prev measurement, we are good.
    rjmp    measure_again                           ; Otherwise, restart the whole measurement phase.
measure_skip_equality_check:

    ; Equality check passed, prepare for next frame.
    mov     reg_temp3, reg_temp2                    ; prev = this
    ldi     reg_temp2, MEASURE_FLAG_INITIALIZED_BM  ; this = clear

    inc     reg_fcount

    ldi     reg_temp, NBR_MEASURE_FRAMES            ; Require fcount # of valid measurements.
    cpse    reg_fcount, reg_temp
    rjmp    measure_frame

    ; We have NBR_MEASURE_FRAMES of valid measurements.
    ; Flags are now in reg_temp3.

#ifdef DBG_TX_ENABLE
    ; Print the measured nbr of lines of vblank * 2
    mov     reg_temp, reg_lcount
    rcall   dbg_tx_push_hex
    rcall   dbg_tx_flush
#endif

measurement_done:
    sbrc    reg_temp3, MEASURE_FLAG_SAW_STREQU_BIT
    rjmp    measure_is_laced                        ; LACED if we saw STREQU at least once during the frame.
    sbrc    reg_temp3, MEASURE_FLAG_SAW_STRLONG_BIT
    rjmp    ntsc                                    ; NTSC (progressive) if we saw STRLONG at least once during the frame.
    rjmp    pal                                     ; PAL (progressive) if not.
measure_is_laced:
    sbrc    reg_temp3, MEASURE_FLAG_SAW_STRLONG_BIT
    rjmp    ntsc                                    ; NTSC (LACED) if we saw STRLONG at least once during the frame.
    rjmp    pal                                     ; PAL (LACED) if not.

measure_again:
    ; Wait a few frames
    ldi     reg_temp, 3
measure_again_delay:
    strobes_wait_for_next_vstart
    dec     reg_temp
    brne    measure_again_delay
    rjmp    measure


; --------------
; PAL NON-LACED
; --------------
pal:
#ifdef DBG_TX_ENABLE
    ldi     YL, low(PM(pal_msg))
    ldi     YH, high(PM(pal_msg))
    rcall   dbg_tx_push_str
    rcall   dbg_tx_flush
#endif
pal_frame:
    strobes_wait_for_next_vstart

    ; VERTICAL BLANK
    ldi     reg_lcount, PAL_VBLANK_LINES
pal_blank_line:
    strobes_wait_for_next_hstart
    out     VPORTD_OUT, reg_zero
    dec     reg_lcount
    brne    pal_blank_line

    clr     reg_line_l
    clr     reg_line_h

    ; DISPLAY AREA
.if PAL_TOTAL_LINES-PAL_VBLANK_LINES < 255
    .error "Visible PAL lines must be at least 255!"
.endif
    ldi     reg_lcount, 255
pal_visible_line:
    strobes_wait_for_next_hstart

    rcall   fmem_prepare_write_address
    rcall   fmem_init_write

    ; It takes 17 write-cycles (34 of our cycles) before we can enable WE/IE.
    ; Set up the read address and init read meanwhile.

    rcall   fmem_prepare_read_address
    rcall   fmem_init_read

    ; It takes 55 read-cycles before we can enable RE/OE
    wait    55

    fmem_start_read_and_write

    ; Clock out pixels
    wait    720

    fmem_stop_read

    rcall   fmem_prepare_read_address
    rcall   fmem_init_read

    ; It takes 55 read-cycles before we can enable RE/OE
    wait    55

    ; Enable output and read
    fmem_start_read

    ; Clocking out pixels
    wait    720

    fmem_stop_read
    fmem_stop_write

    inc     reg_line_l
    dec     reg_lcount
    breq    pal_end_visible_line
    rjmp    pal_visible_line
pal_end_visible_line:

    ldi     reg_lcount, PAL_TOTAL_LINES-PAL_VBLANK_LINES-255
pal_visible_line2:
    strobes_wait_for_next_hstart

    inc     reg_line_l
    adc     reg_line_h, reg_zero
    dec     reg_lcount
    breq    pal_end_visible_line2
    rjmp    pal_visible_line2
pal_end_visible_line2:

    rjmp    pal_frame

measure_msg:
    .db "MEASURE", 13, 10, 0
ntsc_msg:
    .db "NTSC", 13, 10, 0, 0
pal_msg:
    .db "PAL", 13, 10, 0

visible_scanline0:
    wait    FMEM_PREPARE_READ_ADDRESS_CYCLES
    wait    FMEM_INIT_READ_CYCLES
    wait    FMEM_INIT_READ_WAIT_CYCLES
    ldi     reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM | PORTD_FMEM_RSTW_BM

    out     VPORTD_OUT, reg_temp
    ldi     reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    out     VPORTD_OUT, reg_temp
    wait    2*400-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1-3
    wait    2*400

    out     VPORTD_OUT, reg_zero
    wait    2*110-1-RCALL_CYCLES-RET_CYCLES
    ret

visible_scanlineN:
    call    fmem_prepare_read_address
    call    fmem_init_read
    wait    FMEM_INIT_READ_WAIT_CYCLES
    ldi     reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM | PORTD_FMEM_RE_BM | PORTD_FMEM_OE_BM

    out     VPORTD_OUT, reg_temp
    wait    2*400-1-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1-1
    call    fmem_prepare_read_address_while_writing
    call    fmem_init_read_while_writing
    wait    FMEM_INIT_READ_WAIT_CYCLES
    ldi     reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_OE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM

    out     VPORTD_OUT, reg_temp
    wait    2*400-1

    out     VPORTD_OUT, reg_zero
    wait    2*110-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1-1-4-RCALL_CYCLES-RET_CYCLES
    inc     reg_line_l
    ret

.macro visible_scanlineN_and_delay_m
    rcall visible_scanlineN
    nop
    nop
    nop
    nop
.endm

.equ VBLANK_STROBE_CHECK_OFFSET = 2*192-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1

vblank_scanline:
    wait    2*910-RET_CYCLES-RCALL_CYCLES-VBLANK_STROBE_CHECK_OFFSET    ; Wait until next VSTART strobe.
    sbis    VPORTF_IN, PORTF_STRVSTART_PIN                              ; At this point, the strobe should have appeared.
    rjmp    failed_vblank_strobe_check                                  ; If not, prepare to measure again.
    wait    VBLANK_STROBE_CHECK_OFFSET-2                                ; Remainder of vblank scanline.
    ret
failed_vblank_strobe_check:
    pop     reg_temp                                                    ; Remove return address from stack
    pop     reg_temp
    rjmp    measure                                                     ; Return to the measure phase.

ntsc:
#ifdef DBG_TX_ENABLE
    ldi     YL, low(PM(ntsc_msg))
    ldi     YH, high(PM(ntsc_msg))
    rcall   dbg_tx_push_str
    rcall   dbg_tx_flush
#endif
    rcall   sync_to_cck                         ; establish a fixed phase relationship with CCK
    strobes_wait_for_next_vstart
    wait    2*192-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1  ; after hsync
ntsc_field:
    clr     reg_line_l

    rept_rcall  20, vblank_scanline
    wait    2*910

    rcall   visible_scanline0
    rept_m  NTSC_TOTAL_LINES-NTSC_VBLANK_LINES-2, visible_scanlineN_and_delay_m ; rest of the visible scanlines
    rcall   visible_scanlineN

    ; The missing four nops are eaten by the jmp (3c) and the clear of reg_line_l.
    jmp     ntsc_field

; Synchronize execution at a predictable phase relationship with CCK.
; Since the strobes from the GAL are clocked by CCK, we can use a strobe flank + wake-from-idle-sleep to achieve this.
sync_to_cck:
sync_to_cck_wait_for_no_hstart:                 ; Wait for HSTART strobe to be clear.
    sbic    VPORTF_IN, PORTF_STRHSTART_PIN
    rjmp    sync_to_cck_wait_for_no_hstart
sync_to_cck_wait_for_hstart:                    ; Wait for HSTART strobe to be set (so that the rest of the setup
    sbis    VPORTF_IN, PORTF_STRHSTART_PIN      ; doesn't overlap an HSTART strobe).
    rjmp    sync_to_cck_wait_for_hstart

    ldi     reg_temp, SLPCTRL_SMODE_IDLE_gc | SLPCTRL_SEN_bm
    sts     SLPCTRL_CTRLA, reg_temp             ; Make sure sleep mode is IDLE so we get a quick predictable startup.

    ldi     reg_temp, PORT_ISC_RISING_gc
    sts     PORTF_STRHSTART_PINCTRL, reg_temp   ; Enable rising flank interrupt for HSTART strobe.

    sbi     VPORTF_INTFLAGS, PORTF_STRHSTART_PIN; Clear any existing interrupt flag.
    sei                                         ; Enable global interrupts so we can be waken up.
    sleep                                       ; Go to idle sleep until the strobe fires.

    sts     PORTF_STRHSTART_PINCTRL, reg_zero   ; Disable rising flank interrupt for HSTART strobe.
    sts     SLPCTRL_CTRLA, reg_zero             ; Disable sleep.

    nop
    ret
