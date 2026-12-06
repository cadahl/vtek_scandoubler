; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; Control routines for TMS4C2971 field memory

.equ FMEM_INIT_READ_WAIT_CYCLES = 55        ; nr of 28M cycles to wait after setting read address

.cseg

; Initialize, but put the TMS4C2971 in the initial idle state (not even reset yet).
fmem_init:
    ; Clobbers:
    ;	reg_temp
    out     VPORTD_OUT, reg_zero	    ; All control pins inactive for now.
    ldi     reg_temp, PORTD_FMEM_OE_BM | PORTD_FMEM_RE_BM | PORTD_FMEM_RSTR_BM | PORTD_FMEM_RSTW_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    sts     PORTD_DIRSET, reg_temp	    ; Make it an output.
    ret

; Perform reset procedure per the datasheet.
fmem_power_on_reset:
    ldi     reg_temp, PORTD_FMEM_RSTR_BM | PORTD_FMEM_RSTW_BM
    out     VPORTD_OUT, reg_temp
    nop
    out     VPORTD_OUT, reg_zero
    nop
    nop
    nop
    nop
    ldi     reg_temp, PORTD_FMEM_RE_BM
    out     VPORTD_OUT, reg_temp
    wait    96
    ldi     reg_temp, PORTD_FMEM_RSTR_BM
    out     VPORTD_OUT, reg_temp
    out     VPORTD_OUT, reg_zero
    nop
    nop
    nop
    nop
    ldi     reg_temp, PORTD_FMEM_WE_BM
    out     VPORTD_OUT, reg_temp
    wait    96*2
    ldi     reg_temp, PORTD_FMEM_RSTW_BM
    out     VPORTD_OUT, reg_temp
    nop
    out     VPORTD_OUT, reg_zero
    nop
    nop
    nop
    nop

    ret

; Prepare the address registers for a read
.equ FMEM_PREPARE_READ_ADDRESS_CYCLES = 47
.macro fmem_prepare_read_address
    ; Inputs:
    ;	reg_rline_h, reg_rline_l
    ; Outputs:
    ;   reg_A1-reg_A12
    ; Clobbers:
    ;	reg_temp, reg_temp2

    ; The TMS4C2971 has a block size of 80 pixels. We make the block address
    ; wline * 9, which means every line is 720 pixels.
    mov	    reg_temp, reg_line_l
    mov	    reg_temp2, reg_line_h

    lsl	    reg_temp
    rol	    reg_temp2

    lsl	    reg_temp
    rol	    reg_temp2

    lsl	    reg_temp
    rol	    reg_temp2

    add	    reg_temp, reg_line_l
    adc	    reg_temp2, reg_line_h   ; x * 9 == (x << 3) + x

    ldi     reg_A12, PORTD_FMEM_RSTR_BM
    bst     reg_temp2, 3
    bld     reg_A12, PORTD_FMEM_OE_PIN

    clr     reg_A11
    bst     reg_temp2, 2
    bld     reg_A11, PORTD_FMEM_OE_PIN

    clr     reg_A10
    bst     reg_temp2, 1
    bld     reg_A10, PORTD_FMEM_OE_PIN

    clr     reg_A9
    bst     reg_temp2, 0
    bld     reg_A9, PORTD_FMEM_OE_PIN

    clr     reg_A8
    bst     reg_temp, 7
    bld     reg_A8, PORTD_FMEM_OE_PIN

    clr     reg_A7
    bst     reg_temp, 6
    bld     reg_A7, PORTD_FMEM_OE_PIN

    clr     reg_A6
    bst     reg_temp, 5
    bld     reg_A6, PORTD_FMEM_OE_PIN

    clr     reg_A5
    bst     reg_temp, 4
    bld     reg_A5, PORTD_FMEM_OE_PIN

    clr     reg_A4
    bst     reg_temp, 3
    bld     reg_A4, PORTD_FMEM_OE_PIN

    clr     reg_A3
    bst     reg_temp, 2
    bld     reg_A3, PORTD_FMEM_OE_PIN

    clr     reg_A2
    bst     reg_temp, 1
    bld     reg_A2, PORTD_FMEM_OE_PIN

    clr     reg_A1
    bst     reg_temp, 0
    bld     reg_A1, PORTD_FMEM_OE_PIN

    nop
    ; No need for reg_A0 since we have shifted a zero into that position.
.endm

.macro fmem_prepare_read_address_while_writing
    ; Inputs:
    ;	reg_rline_h, reg_rline_l
    ; Outputs:
    ;   reg_A1-reg_A12
    ; Clobbers:
    ;	reg_temp, reg_temp2, reg_temp3

    ; The TMS4C2971 has a block size of 80 pixels. We make the block address
    ; wline * 9, which means every line is 720 pixels.
    mov	    reg_temp, reg_line_l
    mov	    reg_temp2, reg_line_h

    lsl	    reg_temp
    rol	    reg_temp2

    lsl	    reg_temp
    rol	    reg_temp2

    lsl	    reg_temp
    rol	    reg_temp2

    add	    reg_temp, reg_line_l
    adc	    reg_temp2, reg_line_h   ; x * 9 == (x << 3) + x

    ldi     reg_temp3, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM

    ldi     reg_A12, PORTD_FMEM_RSTR_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    bst     reg_temp2, 3
    bld     reg_A12, PORTD_FMEM_OE_PIN

    mov     reg_A11, reg_temp3
    bst     reg_temp2, 2
    bld     reg_A11, PORTD_FMEM_OE_PIN

    mov     reg_A10, reg_temp3
    bst     reg_temp2, 1
    bld     reg_A10, PORTD_FMEM_OE_PIN

    mov     reg_A9, reg_temp3
    bst     reg_temp2, 0
    bld     reg_A9, PORTD_FMEM_OE_PIN

    mov     reg_A8, reg_temp3
    bst     reg_temp, 7
    bld     reg_A8, PORTD_FMEM_OE_PIN

    mov     reg_A7, reg_temp3
    bst     reg_temp, 6
    bld     reg_A7, PORTD_FMEM_OE_PIN

    mov     reg_A6, reg_temp3
    bst     reg_temp, 5
    bld     reg_A6, PORTD_FMEM_OE_PIN

    mov     reg_A5, reg_temp3
    bst     reg_temp, 4
    bld     reg_A5, PORTD_FMEM_OE_PIN

    mov     reg_A4, reg_temp3
    bst     reg_temp, 3
    bld     reg_A4, PORTD_FMEM_OE_PIN

    mov     reg_A3, reg_temp3
    bst     reg_temp, 2
    bld     reg_A3, PORTD_FMEM_OE_PIN

    mov     reg_A2, reg_temp3
    bst     reg_temp, 1
    bld     reg_A2, PORTD_FMEM_OE_PIN

    mov     reg_A1, reg_temp3
    bst     reg_temp, 0
    bld     reg_A1, PORTD_FMEM_OE_PIN

    ; No need for reg_A0 since we have shifted a zero into that position.
.endm

; Reset the read side of the field memory and transfer the read address.
.equ FMEM_INIT_READ_CYCLES = 18
.macro fmem_init_read
    ; Inputs:
    ;   reg_A1-reg_A12
    ; Clobbers:
    ;   reg_temp
    ldi     reg_temp, PORTD_FMEM_RSTR_BM | PORTD_FMEM_RE_BM
    out     VPORTD_OUT, reg_temp                            ; RSTR=1 OE=0   RE=1 First clock
    ldi     reg_temp, PORTD_FMEM_OE_BM | PORTD_FMEM_RE_BM   ; RSTR=1 OE=0   RE=1 Second clock
    out     VPORTD_IN, reg_temp                             ; RSTR=1 OE=1   RE=0 Third clock
    nop                                                     ; RSTR=1 OE=1   RE=0 Fourth clock
    out     VPORTD_OUT, reg_A12                             ; RSTR=0 OE=A12 RE=0 Fifth clock
    out     VPORTD_OUT, reg_A11                             ; RSTR=0 OE=A11 RE=0 Sixth clock
    out     VPORTD_OUT, reg_A10                             ; RSTR=0 OE=A10 RE=0 Seventh clock
    out     VPORTD_OUT, reg_A9                              ; RSTR=0 OE=A9  RE=0 Eighth clock
    out     VPORTD_OUT, reg_A8                              ; RSTR=0 OE=A8  RE=0 Ninth clock
    out     VPORTD_OUT, reg_A7                              ; RSTR=0 OE=A7  RE=0 Tenth clock
    out     VPORTD_OUT, reg_A6                              ; RSTR=0 OE=A6  RE=0 Eleventh clock
    out     VPORTD_OUT, reg_A5                              ; RSTR=0 OE=A5  RE=0 Twelfth clock
    out     VPORTD_OUT, reg_A4                              ; RSTR=0 OE=A4  RE=0 Thirteenth clock
    out     VPORTD_OUT, reg_A3                              ; RSTR=0 OE=A3  RE=0 Fourteenth clock
    out     VPORTD_OUT, reg_A2                              ; RSTR=0 OE=A2  RE=0 Fifteenth clock
    out     VPORTD_OUT, reg_A1                              ; RSTR=0 OE=A1  RE=0 Sixteenth clock
    cbi     VPORTD_OUT, PORTD_FMEM_OE_PIN                   ; RSTR=0 OE=0   RE=0 Seventeenth clock
.endm

.macro fmem_init_read_while_writing
    ; Inputs:
    ;   reg_A1-reg_A12
    ; Clobbers:
    ;   reg_temp
    ldi     reg_temp, PORTD_FMEM_RSTR_BM | PORTD_FMEM_RE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    out     VPORTD_OUT, reg_temp                            ; RSTR=1 OE=0   RE=1 First clock
    ldi     reg_temp, PORTD_FMEM_OE_BM | PORTD_FMEM_RE_BM   ; RSTR=1 OE=0   RE=1 Second clock
    out     VPORTD_IN, reg_temp                             ; RSTR=1 OE=1   RE=0 Third clock
    nop                                                     ; RSTR=1 OE=1   RE=0 Fourth clock
    out     VPORTD_OUT, reg_A12                             ; RSTR=0 OE=A12 RE=0 Fifth clock
    out     VPORTD_OUT, reg_A11                             ; RSTR=0 OE=A11 RE=0 Sixth clock
    out     VPORTD_OUT, reg_A10                             ; RSTR=0 OE=A10 RE=0 Seventh clock
    out     VPORTD_OUT, reg_A9                              ; RSTR=0 OE=A9  RE=0 Eighth clock
    out     VPORTD_OUT, reg_A8                              ; RSTR=0 OE=A8  RE=0 Ninth clock
    out     VPORTD_OUT, reg_A7                              ; RSTR=0 OE=A7  RE=0 Tenth clock
    out     VPORTD_OUT, reg_A6                              ; RSTR=0 OE=A6  RE=0 Eleventh clock
    out     VPORTD_OUT, reg_A5                              ; RSTR=0 OE=A5  RE=0 Twelfth clock
    out     VPORTD_OUT, reg_A4                              ; RSTR=0 OE=A4  RE=0 Thirteenth clock
    out     VPORTD_OUT, reg_A3                              ; RSTR=0 OE=A3  RE=0 Fourteenth clock
    out     VPORTD_OUT, reg_A2                              ; RSTR=0 OE=A2  RE=0 Fifteenth clock
    out     VPORTD_OUT, reg_A1                              ; RSTR=0 OE=A1  RE=0 Sixteenth clock
    cbi     VPORTD_OUT, PORTD_FMEM_OE_PIN                   ; RSTR=0 OE=0   RE=0 Seventeenth clock
.endm
