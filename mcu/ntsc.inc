; --------------------
;   VTek ScanDoubler
;    MAIN FIRMWARE
;  (c)2026 Carl Ådahl
; --------------------

.equ NTSC_TOTAL_LINES       = 263
.equ NTSC_VBLANK_LINES      = 21

.equ NTSC_FIELD_C           = 1820  ; cycles for a whole field
.equ NTSC_INITIAL_OFFSET_C  = 120   ; cycles from STRVSTART before field loop
.equ NTSC_RSTART1_C         = 168
.equ NTSC_WSTART_C          = 152
.equ NTSC_REND1_C           = 568
.equ NTSC_RSTART2_C         = 190
.equ NTSC_WEND_C            = 682
.equ NTSC_REND2_C           = 38
.equ NTSC_TAIL_C            = 22

ntsc_vblank_scanline_simple:
    wait        NTSC_FIELD_C - RCALL_C - RET_C
    ret

ntsc_vblank_scanline:
    wait        NTSC_FIELD_C - NTSC_INITIAL_OFFSET_C - RCALL_C
    sbis        VPORTF_IN, PORTF_STRVSTART_PIN                  ; (1c/2c) At this point, the strobe should have appeared.
    rjmp        ntsc_failed_vblank_strobe_check                 ; (2c) If not, prepare to measure again.
    wait        NTSC_INITIAL_OFFSET_C - RJMP_C - RET_C          ; Remainder of vblank scanline.
    ret
ntsc_failed_vblank_strobe_check:
    pop         reg_temp                                        ; Remove return address from stack
    pop         reg_temp
    rjmp        measure                                         ; Return to the measure phase.

.macro ntsc_delay_and_visible_scanlineN
    nop
    nop
    nop
    nop
    rcall       ntsc_visible_scanlineN
.endm

ntsc_visible_scanline0:
    clr         reg_addr_h
    clr         reg_addr_l
    wait        NTSC_RSTART1_C - RCALL_C - 1 - 1

    ; (RStart1)
    wait        NTSC_WSTART_C - 1
    ldi         reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM | PORTD_FMEM_RSTW_BM
    ; WStart
    out         VPORTD_OUT, reg_temp
    nop
    cbi         VPORTD_OUT, PORTD_FMEM_RSTW_PIN
    wait        NTSC_REND1_C - 3
    ; (REnd)
    wait        NTSC_RSTART2_C
    ; (RStart2)
    wait        NTSC_WEND_C
    ; WEnd
    out         VPORTD_OUT, reg_zero
    wait        NTSC_REND2_C - 1
    ; (REnd2)
    wait        NTSC_TAIL_C - RET_C - 4
    ret

ntsc_visible_scanlineN:
    wait        NTSC_RSTART1_C - RCALL_C - FMEM_PREPARE_READ_ADDRESS_C - FMEM_INIT_READ_C - FMEM_INIT_READ_WAIT_C
    fmem_prepare_read_address
    fmem_init_read
    wait        FMEM_INIT_READ_WAIT_C
    ; RStart1
    sbi         VPORTD_OUT, PORTD_FMEM_RE_PIN
    wait        CROP_LEFT
    sbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        NTSC_WSTART_C - 1 - CROP_LEFT - 1 - 1
    sbi         VPORTD_OUT, PORTD_FMEM_IE_PIN
    ; WStart
    sbi         VPORTD_OUT, PORTD_FMEM_WE_PIN
    wait        NTSC_REND1_C - 1 - OSD_OFFSET_X - OSD_LINE_C - NTSC_REND2_C ; NOTE: this compensates for the offset in the odd scanline
    rcall       osd_line
    wait        OSD_OFFSET_X - (1 + CROP_RIGHT)                             ; NOTE: this compensates for the offset in the odd scanline

    ; REnd1
    cbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        1 + CROP_RIGHT
    wait        NTSC_REND2_C
    wait        NTSC_RSTART2_C - 1 - FMEM_PREPARE_READ_ADDRESS_C - FMEM_INIT_READ_C - FMEM_INIT_READ_WAIT_C - 1
    fmem_prepare_read_address_while_writing
    fmem_init_read_while_writing
    wait        FMEM_INIT_READ_WAIT_C
    ldi         reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    ; RStart2
    out         VPORTD_OUT, reg_temp
    wait        CROP_LEFT
    sbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        NTSC_WEND_C - 2 - CROP_LEFT - OSD_OFFSET_X - OSD_LINE_C
    rcall       osd_line
    wait        OSD_OFFSET_X - 1 - CROP_RIGHT

    cbi         VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait        CROP_RIGHT

    ; WEnd
    cbi         VPORTD_OUT, PORTD_FMEM_WE_PIN
    cbi         VPORTD_OUT, PORTD_FMEM_IE_PIN
    wait        NTSC_REND2_C - 2
    ; REnd2
    out         VPORTD_OUT, reg_zero
    wait        NTSC_TAIL_C - 1 - 1 - 2 - 4 - RET_C
    inc         reg_line_l
    adiw        reg_addr_l, 9
    ret

ntsc:
#ifdef DBG_TX_ENABLE
    ldi         YL, low(PM(ntsc_msg))
    ldi         YH, high(PM(ntsc_msg))
    rcall       dbg_tx_push_str
    rcall       dbg_tx_flush
#endif
    clr         reg_line_l
    rcall       osd_show
    rcall       sync_to_cck                         ; establish a fixed phase relationship with CCK
    strobes_wait_for_next_vstart
    wait        NTSC_INITIAL_OFFSET_C
ntsc_field:
    osd_update_frame
    wait        NTSC_FIELD_C - OSD_UPDATE_FRAME_C

    rept_rcall  9, ntsc_vblank_scanline_simple
    rept_rcall  2, ntsc_vblank_scanline
    rept_rcall  9, ntsc_vblank_scanline_simple

    rcall       ntsc_visible_scanline0
    rept_m      NTSC_TOTAL_LINES - NTSC_VBLANK_LINES - 1, ntsc_delay_and_visible_scanlineN ; rest of the visible scanlines

    clr         reg_line_l                          ; (1c)
    jmp         ntsc_field                          ; (3c)
