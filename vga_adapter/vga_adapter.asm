; -------------------------
;  VTek ScanDoubler Rev. 2
;   sync doubler firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------

.nolist
.include "AVR32DD14def.inc"
.list

.include "helpers.inc"

.def reg_zero                   = r0
.def reg_flags                  = r1
.def reg_saved_sreg             = r2

.def reg_hcount_l               = r16
.def reg_hcount_h               = r17

.def reg_filter_off             = r25
.def reg_filter_index           = r18
.def reg_vsync_active           = r19
.def reg_temp                   = r20
.def reg_temp2                  = r21
.def reg_isr_temp               = r22
.def reg_isr_temp2              = r23

DECLARE_PIN(PORTA, HSYNC_IN, 0)
DECLARE_PIN(PORTA, VSYNC_IN, 1)

DECLARE_PIN(PORTC, G3, 2)
DECLARE_PIN(PORTC, VSYNC_OUT, 3)    ; PC3 is

DECLARE_PIN(PORTD, HSYNC_OUT, 6)    ; PD6 is CCL LUT2 output

//DECLARE_FLAG(FLAG, FOO, 0)

.equ HCOUNT_INITIAL_GUESS    = 1536
.equ HCOUNT_MIN              = 1200
.equ HCOUNT_MAX              = 1900
.equ HCOUNT_HSYNC_OUT_PW     = 180

.cseg
.org    0
    rjmp    reset


.org TCB0_INT_vect
    rjmp    tcb0_capture

.org    INT_VECTORS_SIZE

reset:
    cli

    clr     reg_zero
    clr     reg_flags

    ldi     reg_temp, CPU_CCP_IOREG_gc              ; CCP key, we want to change IO regs.
    ldi     reg_temp2, CLKCTRL_FRQSEL_24M_gc
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_OSCHFCTRLA, reg_temp2           ; Use internal hf oscillator at the full 24MHz.

    ldi     reg_temp, CPU_CCP_IOREG_gc
    out     CPU_CCP, reg_temp
    sts     CLKCTRL_MCLKCTRLB, reg_zero

    ldi     reg_temp2, CLKCTRL_RUNSTDBY_bm | CLKCTRL_MULFAC_2X_gc
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_PLLCTRLA, reg_temp2             ; For TCD0 we want a PLL doubled 48MHz for precision.

wait_for_pll:
    lds     reg_temp, CLKCTRL_MCLKSTATUS
    sbrs    reg_temp, CLKCTRL_PLLS_bp
    rjmp    wait_for_pll

    ldi     reg_temp, PORT_INVEN_bm
;    sts     PORTA_HSYNC_IN_PINCTRL, reg_temp        ; HSYNC is active low, so invert the input pin.
    sts     PORTA_VSYNC_IN_PINCTRL, reg_temp        ; HSYNC is active low, so invert the input pin.

    ldi     reg_temp, EVSYS_CHANNEL0_PORTA_PIN0_gc
    sts     EVSYS_CHANNEL0, reg_temp                ; HSYNC in -> evsys channel 0

    ldi     reg_temp, EVSYS_USER_CHANNEL0_gc
    sts     EVSYS_USERTCB0CAPT, reg_temp            ; Wire evsys channel 0 to TCB0 capture event.

    ldi     reg_temp, TCB_CNTMODE_FRQ_gc | TCB_ASYNC_bm
    sts     TCB0_CTRLB, reg_temp                    ; TCB0 will count the ticks between incoming HSYNC pulses.
    ldi     reg_temp, TCB_CAPTEI_bm
    sts     TCB0_EVCTRL, reg_temp                   ; Enable TCB0 capture on event.
    ldi     reg_temp, TCB_CAPT_bm
    sts     TCB0_INTCTRL, reg_temp                  ; Enable TCB0 capture interrupt.
    ldi     reg_temp, TCB_ENABLE_bm
    sts     TCB0_CTRLA, reg_temp                    ; Enable TCB0.

    ldi     reg_temp, PORTC_VSYNC_OUT_BM
    sts     PORTC_OUTSET, reg_temp
    sts     PORTC_DIRSET, reg_temp

    ldi     reg_temp, PORTD_HSYNC_OUT_BM
    sts     PORTD_DIRSET, reg_temp

    ; Four Ramp mode
    ldi     reg_temp, TCD_WGMODE_FOURRAMP_gc
    sts     TCD0_CTRLB, reg_temp

    ; DTA: start WOA immediately for initial acquisition
    sts     TCD0_CMPASETL, reg_zero
    sts     TCD0_CMPASETH, reg_zero

    ; OTA: keep WOA active until external HSYNC event
    ldi     reg_temp, 0xFF
    ldi     reg_temp2, 0x0F
    sts     TCD0_CMPACLRL, reg_temp
    sts     TCD0_CMPACLRH, reg_temp2

    ; DTB: initial estimate, H - 2W - L - 1
    ldi     reg_temp, low(HCOUNT_INITIAL_GUESS - HCOUNT_HSYNC_OUT_PW - 1)
    ldi     reg_temp2, high(HCOUNT_INITIAL_GUESS - HCOUNT_HSYNC_OUT_PW - 1)
    sts     TCD0_CMPBSETL, reg_temp
    sts     TCD0_CMPBSETH, reg_temp2

    ; OTB: output pulse width
    ldi     reg_temp, low(HCOUNT_HSYNC_OUT_PW - 1)
    ldi     reg_temp2, high(HCOUNT_HSYNC_OUT_PW - 1)
    sts     TCD0_CMPBCLRL, reg_temp
    sts     TCD0_CMPBCLRH, reg_temp2

    ldi     reg_temp, CPU_CCP_IOREG_gc
    ldi     reg_temp2, TCD_CMPAEN_bm | TCD_CMPBEN_bm
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     TCD0_FAULTCTRL, reg_temp2

    ldi     reg_temp, EVSYS_USER_CHANNEL0_gc
    sts     EVSYS_USERTCD0INPUTA, reg_temp
    sts     EVSYS_USERTCD0INPUTB, reg_zero                      ; EVSYS channel 0 feeds into TCD0 input A.

    ldi     reg_temp, TCD_INPUTMODE_EDGETRIG_gc
    sts     TCD0_INPUTCTRLA, reg_temp
    sts     TCD0_INPUTCTRLB, reg_zero                           ;

    ldi     reg_temp, TCD_TRIGEI_bm | TCD_EDGE_FALL_LOW_gc | TCD_CFG_ASYNC_gc
    sts     TCD0_EVCTRLA, reg_temp
    sts     TCD0_EVCTRLB, reg_zero

wait_for_tcd_ready:
    lds     reg_temp, TCD0_STATUS
    sbrs    reg_temp, TCD_ENRDY_bp
    rjmp    wait_for_tcd_ready

    ldi     reg_temp, TCD_CLKSEL_PLL_gc | TCD_ENABLE_bm
    sts     TCD0_CTRLA, reg_temp

    rcall   setup_ccl

    ldi     reg_temp, SLPCTRL_SMODE_IDLE_gc | SLPCTRL_SEN_bm
    sts     SLPCTRL_CTRLA, reg_temp                             ; Enable idle sleep so that the CPU doesn't delay the ISR by running >1 cycle instructions.

    ldi     reg_filter_off, 0
    ldi     reg_filter_index, 0

    sei                                                         ; Enable interrupts

mainloop:
    sleep
    rjmp    mainloop

.equ HCOUNT_HSYNC_IN_PW = 150
.equ TCD_SYNC_LATENCY   = 3
tcb0_capture:
    in      reg_saved_sreg, CPU_SREG

    sbic    VPORTA_IN, PORTA_VSYNC_IN_PIN
    rjmp    is_vsync
    sbi     VPORTC_OUT, PORTC_VSYNC_OUT_PIN
    rjmp    after_vsync
is_vsync:
    cbi     VPORTC_OUT, PORTC_VSYNC_OUT_PIN
after_vsync:

    mov     reg_isr_temp, reg_hcount_l
    mov     reg_isr_temp2, reg_hcount_h

    lds     reg_hcount_l, TCB0_CCMPL                    ; Grab current HCOUNT
    lds     reg_hcount_h, TCB0_CCMPH

    add     reg_hcount_l, reg_isr_temp
    adc     reg_hcount_h, reg_isr_temp2

    subi    reg_hcount_l, low(-1)
    sbci    reg_hcount_h, high(-1)

    lsr     reg_hcount_h
    ror     reg_hcount_l

    cpi     reg_hcount_l, low(HCOUNT_MIN)
    ldi     reg_isr_temp, high(HCOUNT_MIN)
    cpc     reg_hcount_h, reg_isr_temp                 ; Check HCOUNT against reasonable lower bound
    brlo    capture_error

    cpi     reg_hcount_l, low(HCOUNT_MAX)
    ldi     reg_isr_temp, high(HCOUNT_MAX)
    cpc     reg_hcount_h, reg_isr_temp                 ; Check HCOUNT against reasonable upper bound
    brsh    capture_error

    ; Check that TCD is ready for another update
    lds     reg_isr_temp, TCD0_STATUS
    sbrs    reg_isr_temp, TCD_CMDRDY_bp
    rjmp    capture_error

    ; CMPASET = H - P - 1
    mov     reg_isr_temp, reg_hcount_l
    mov     reg_isr_temp2, reg_hcount_h

    subi    reg_isr_temp, low(HCOUNT_HSYNC_OUT_PW + 1)
    sbci    reg_isr_temp2, high(HCOUNT_HSYNC_OUT_PW + 1)

    sts     TCD0_CMPASETL, reg_isr_temp
    sts     TCD0_CMPASETH, reg_isr_temp2

    ; CMPBSET = H - P - 1

    mov     reg_isr_temp, reg_hcount_l
    mov     reg_isr_temp2, reg_hcount_h

    subi    reg_isr_temp, low(HCOUNT_HSYNC_OUT_PW + 1)
    sbci    reg_isr_temp2, high(HCOUNT_HSYNC_OUT_PW + 1)

    sts     TCD0_CMPBSETL, reg_isr_temp
    sts     TCD0_CMPBSETH, reg_isr_temp2

    ; CMPBCLR = P - 1
    ldi     reg_isr_temp, low(HCOUNT_HSYNC_OUT_PW - 1)
    ldi     reg_isr_temp2, high(HCOUNT_HSYNC_OUT_PW - 1)

    sts     TCD0_CMPBCLRL, reg_isr_temp
    sts     TCD0_CMPBCLRH, reg_isr_temp2

    ; Synchronize
    ldi     reg_isr_temp, TCD_SYNC_bm
    sts     TCD0_CTRLE, reg_isr_temp

capture_error:
    out     CPU_SREG, reg_saved_sreg
    reti


setup_ccl:
    ldi     reg_temp, PORTMUX_LUT2_ALT1_gc
    sts     PORTMUX_CCLROUTEA, reg_temp                         ; Set PORTMUX for CCL so that LUT2_OUT -> PD6.
    ldi     reg_temp, CCL_INSEL0_TCD0_gc | CCL_INSEL1_TCD0_gc
    sts     CCL_LUT2CTRLB, reg_temp                             ; LUT2: IN0 is TCD0 WOA, IN1 is TCD0 WOB
    ldi     reg_temp, CCL_INSEL2_MASK_gc
    sts     CCL_LUT2CTRLC, reg_temp                             ; LUT2: IN2 is zero
    ldi     reg_temp, 0x01
    sts     CCL_TRUTH2, reg_temp                                ; LUT2: result is NOR of the two TCD0 wave outputs (and zero)
    ldi     reg_temp, CCL_ENABLE_bm | CCL_OUTEN_bm
    sts     CCL_LUT2CTRLA, reg_temp                             ; Enable LUT2
    ldi     reg_temp, CCL_ENABLE_bm
    sts     CCL_CTRLA, reg_temp                                 ; And enable CCL
    ret

.dseg
filter_prealign:
    .org    (filter_prealign + 255) & 0xFFFF00
filter:
    .byte   256
