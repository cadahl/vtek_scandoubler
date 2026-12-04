; -------------------------
;  VTek ScanDoubler Rev. 1
;     DUBLINA firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------

.cseg
hcount_init:
    ldi     reg_temp, EVSYS_CHANNEL4_PORTF_PIN1_gc
    sts     EVSYS_CHANNEL4, reg_temp            ; wire PF1 to evsys channel 4

    ldi     reg_temp, EVSYS_USER_CHANNEL4_gc
    sts     EVSYS_USERTCA0CNTB, reg_temp        ; wire evsys channel 4 to input B on the timer

    sts     TCA0_SINGLE_CTRLA, reg_zero         ; disable timer

    ldi     reg_temp, TCA_SINGLE_WGMODE_NORMAL_gc
    sts     TCA0_SINGLE_CTRLB, reg_temp         ; timer in normal mode

    ldi     reg_temp, TCA_SINGLE_EVACTB_RESTART_POSEDGE_gc | TCA_SINGLE_CNTBEI_bm
    sts     TCA0_SINGLE_EVCTRL, reg_temp        ; restart timer on PF1 rising flank

    sts     TCA0_SINGLE_CNTL, reg_zero
    sts     TCA0_SINGLE_CNTH, reg_zero          ; zero the timer counter

    ldi     reg_temp, TCA_SINGLE_CLKSEL_DIV2_gc | TCA_SINGLE_ENABLE_bm
    sts     TCA0_SINGLE_CTRLA, reg_temp         ; 14M freq = hi-res pixels. Enable it.
    ret

; Wait for the given counter value to pass
.macro hcount_wait
    ; Clobbers:
    ;   reg_temp, XL, XH
    ldi     reg_temp, low(@0)                   ; (1c)
    sts     TCA0_SINGLE_CMP0L, reg_temp         ; (2c)
    ldi     reg_temp, high(@0)                  ; (1c)
    sts     TCA0_SINGLE_CMP0H, reg_temp         ; (2c)
    ldi     reg_temp, TCA_SINGLE_CMP0_bm        ; (1c)
    sts     TCA0_INTFLAGS, reg_temp             ; (2c)
waitloop:
    lds     reg_temp, TCA0_INTFLAGS             ; (3c)
    sbrs    reg_temp, TCA_CMP0_bp               ; (1c/2c)
    rjmp    waitloop                            ; (2c)
.endm
