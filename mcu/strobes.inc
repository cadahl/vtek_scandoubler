; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; Strobes from GAL

    .cseg
strobes_init:
    ; Clobbers:
    ;   reg_temp
    ldi     reg_temp, PORTF_STRHSTART_BM | PORTF_STREQU_BM | PORTF_STRVSTART_BM | PORTF_STRLONG_BM
    sts     PORTF_DIRCLR, reg_temp
    ret

.macro strobes_wait_for_next_vstart
    ; Clobbers:
    ;   reg_temp
wait_until_not_in_vblank:
    strobes_wait_for_next_hstart
    sbrc    reg_temp, PORTF_STRVSTART_PIN
    rjmp    wait_until_not_in_vblank
wait_until_in_vblank:
    strobes_wait_for_next_hstart
    sbrs    reg_temp, PORTF_STRVSTART_PIN
    rjmp    wait_until_in_vblank
.endm

.macro strobes_wait_for_next_hstart
    ; Output:
    ;   reg_temp
strobes_wait_for_next_hstart_loop:          ; Loop until next HSTART
    in	    reg_temp, VPORTF_IN       ; Read all the interrupt flags now.
    sbrs    reg_temp, PORTF_STRHSTART_PIN
    rjmp    strobes_wait_for_next_hstart_loop
.endm
