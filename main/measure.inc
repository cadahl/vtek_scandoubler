; --------------------
;   VTek ScanDoubler
;  MAINBOARD FIRMWARE 
;  (c)2026 Carl Ådahl
; --------------------
; Measure - determine and switch to PAL/NTSC and LACED/PROGRESSIVE mode

DECLARE_FLAG(MEASURE_FLAG, INITIALIZED, 0)
DECLARE_FLAG(MEASURE_FLAG, SAW_STREQU, 1)
DECLARE_FLAG(MEASURE_FLAG, SAW_STRLONG, 2)

.equ NBR_MEASURE_FRAMES = 16    ; Number of frames over which measurements must agree.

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
    ldi     reg_temp, 1
measure_again_delay:
    strobes_wait_for_next_vstart
    dec     reg_temp
    brne    measure_again_delay
    rjmp    measure
