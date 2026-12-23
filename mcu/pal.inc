; --------------------
;   VTek ScanDoubler
;  MAINBOARD FIRMWARE
;  (c)2026 Carl Ådahl
; --------------------

.equ PAL_TOTAL_LINES        = 313
.equ PAL_VBLANK_LINES       = 26

.equ PAL_FIELD_C            = 1816  ; cycles for a whole field
.equ PAL_INITIAL_OFFSET_C   = 120   ; cycles from STRVSTART before field loop
.equ PAL_RSTART1_C          = 168
.equ PAL_WSTART_C           = 152
.equ PAL_REND1_C            = 568
.equ PAL_RSTART2_C          = 190
.equ PAL_WEND_C             = 682
.equ PAL_REND2_C            = 38
.equ PAL_TAIL_C             = 22

.cseg

pal_vblank_scanline_simple:
    wait        PAL_FIELD_C - RCALL_C - RET_C
    ret

pal_vblank_scanline:
    wait        PAL_FIELD_C - PAL_INITIAL_OFFSET_C - RCALL_C
    sbis        VPORTF_IN, PORTF_STRVSTART_PIN          ; (1c/2c) At this point, the strobe should have appeared.
    rjmp        pal_failed_vblank_strobe_check          ; (2c) If not, prepare to measure again.
    wait        PAL_INITIAL_OFFSET_C - RJMP_C - RET_C
    ret
pal_failed_vblank_strobe_check:
    pop         reg_temp                            ; Remove return address from stack
    pop         reg_temp
    rjmp        measure                             ; Return to the measure phase.

pal_visible_scanline0:
    clr         reg_addr_h
    clr         reg_addr_l
    wait        PAL_RSTART1_C - RCALL_C - 1 - 1

    ; (RStart1)
    wait        PAL_WSTART_C-1
    ldi         reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM | PORTD_FMEM_RSTW_BM
    ; WStart
    out         VPORTD_OUT, reg_temp
    nop
    cbi         VPORTD_OUT, PORTD_FMEM_RSTW_PIN
    wait        PAL_REND1_C - 3 + PAL_RSTART2_C + PAL_WEND_C
    ; (REnd)
;    wait
    ; (RStart2)
 ;   wait        PAL_WEND_C
    ; WEnd
    out         VPORTD_OUT, reg_zero
    wait        PAL_REND2_C - 1
    ; (REnd2)
    wait        PAL_TAIL_C - RET_C - 4
    ret

pal_visible_scanlineN:
    wait        PAL_RSTART1_C - RCALL_C - FMEM_PREPARE_READ_ADDRESS_C - FMEM_INIT_READ_C - FMEM_INIT_READ_WAIT_C
    fmem_prepare_read_address
    fmem_init_read
    wait        FMEM_INIT_READ_WAIT_C
    ; RStart1
    sbi         VPORTD_OUT, PORTD_FMEM_RE_PIN
    wait        CROP_LEFT
    sbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        PAL_WSTART_C - 1 - CROP_LEFT - 1 - 1
    sbi         VPORTD_OUT, PORTD_FMEM_IE_PIN
    ; WStart
    sbi         VPORTD_OUT, PORTD_FMEM_WE_PIN
    wait        PAL_REND1_C - 1 - OSD_OFFSET_X - OSD_LINE_C - PAL_REND2_C; NOTE: PAL_REND2_C compensates for the offset in the odd scanline
    rcall       osd_line
    wait        OSD_OFFSET_X - (1 + CROP_RIGHT)

    ; REnd1
    cbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        1 + CROP_RIGHT
    wait        PAL_REND2_C                                             ; NOTE: PAL_REND2_C compensates for the offset in the odd scanline
    wait        PAL_RSTART2_C - 1 - FMEM_PREPARE_READ_ADDRESS_C - FMEM_INIT_READ_C - FMEM_INIT_READ_WAIT_C - 1
    fmem_prepare_read_address_while_writing
    fmem_init_read_while_writing
    wait        FMEM_INIT_READ_WAIT_C
    ldi         reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    ; RStart2
    out         VPORTD_OUT, reg_temp
    wait        CROP_LEFT
    sbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        PAL_WEND_C - 2 - CROP_LEFT - OSD_OFFSET_X - OSD_LINE_C
    rcall       osd_line
    wait        OSD_OFFSET_X - 1 - CROP_RIGHT

    cbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        CROP_RIGHT

    ; WEnd
    cbi         VPORTD_OUT, PORTD_FMEM_WE_PIN
    cbi         VPORTD_OUT, PORTD_FMEM_IE_PIN
    wait        PAL_REND2_C - 2
    ; REnd2
    out         VPORTD_OUT, reg_zero
    wait        PAL_TAIL_C - 1 - 1 - 2 - 4 - RET_C
    inc         reg_line_l
    adiw        reg_addr_l, 9
    ret

pal:
#ifdef DBG_TX_ENABLE
    ldi         YL, low(PM(pal_msg))
    ldi         YH, high(PM(pal_msg))
    rcall       dbg_tx_push_str
    rcall       dbg_tx_flush
#endif
    clr         reg_line_l
    call        osd_show
    rcall       sync_to_cck                         ; establish a fixed phase relationship with CCK
    strobes_wait_for_next_vstart
    wait        120
pal_field:
    osd_update_frame
    wait        PAL_FIELD_C - 3 - OSD_UPDATE_FRAME_C    ; 3 cycles from the end of the loop
    rept_rcall  9, pal_vblank_scanline_simple
    rept_rcall  2, pal_vblank_scanline
    rept_rcall  13, pal_vblank_scanline_simple

    rcall       pal_visible_scanline0
    rept_rcall  PAL_TOTAL_LINES - PAL_VBLANK_LINES - 1, pal_visible_scanlineN ; rest of the visible scanlines

    clr         reg_line_l                          ; (1c)
    rjmp        pal_field                           ; (2c)
