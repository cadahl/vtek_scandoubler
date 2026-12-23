; ----------------------
;    VTek ScanDoubler
;  VGA ADAPTER FIRMWARE
;   (c)2026 Carl Ådahl
; ----------------------

.nolist
.include "AVR32DD14def.inc"
.list

.include "helpers.inc"

.def reg_zero                   = r0
.def reg_flags                  = r1
.def reg_vsync_line_max         = r2

.def reg_hsync                  = r16
.def reg_vsync_line             = r17
.def reg_vsync_mask             = r18

.def reg_temp                   = r20
.def reg_temp2                  = r21

DECLARE_PIN(PORTA, G3, 1)       ; USART RX

DECLARE_PIN(PORTC, HSYNC_IN, 1)
DECLARE_PIN(PORTC, VSYNC_IN, 2)

DECLARE_PIN(PORTD, HSYNC_OUT, 5)
DECLARE_PIN(PORTD, VSYNC_OUT, 6)

//DECLARE_FLAG(FLAG, FOO, 0)

.equ AMIGA_SCANLINE_CYCLES      = 910
.equ VGA_SCANLINE_CYCLES        = AMIGA_SCANLINE_CYCLES / 2
.equ HSYNC_CYCLES               = 52
.equ VGA_EARLY_START_CYCLES     = 56

.cseg
.org    0
    rjmp    reset

.org PORTC_PORT_vect
    cli
    sbi     VPORTC_INTFLAGS, PORTC_HSYNC_IN_PIN
    reti

.org    INT_VECTORS_SIZE

reset:
    cli

    clr     reg_zero
    clr     reg_flags

    ldi     reg_temp, 3
    mov     reg_vsync_line_max, reg_temp

    ldi     reg_hsync, PORTD_HSYNC_OUT_BM

    ldi     reg_temp, CPU_CCP_IOREG_gc              ; CCP key, we want to change IO regs.
    ldi     reg_temp2, CLKCTRL_FRQRANGE_16M_gc | CLKCTRL_SELHF_EXTCLOCK_gc | CLKCTRL_ENABLE_bm
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_XOSCHFCTRLA, reg_temp2          ; Use external clock, it's _C1 so around 3.5 MHz.

    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_MCLKCTRLB, reg_zero             ; Turn off prescaler.

    ldi     reg_temp2, CLKCTRL_CLKSEL_EXTCLK_gc     ; Use external clock.
    out     CPU_CCP, reg_temp                       ; Unlock for four cycles.
    sts     CLKCTRL_MCLKCTRLA, reg_temp2

clock_wait:
    lds     reg_temp2, CLKCTRL_MCLKSTATUS           ; Loop until main clock has switched over.
    sbrc    reg_temp2, CLKCTRL_SOSC_bp
    rjmp    clock_wait

    ldi     reg_temp, PORT_INVEN_bm
    sts     PORTC_VSYNC_IN_PINCTRL, reg_temp        ; VSYNC input (active low - inverted in this firmware)
    sts     PORTC_HSYNC_IN_PINCTRL, reg_temp        ; HSYNC input (active low - inverted in this firmware)
    sts     PORTD_HSYNC_OUT_PINCTRL, reg_temp       ; HSYNC output (active low - inverted in this firmware)
    sts     PORTD_VSYNC_OUT_PINCTRL, reg_temp       ; VSYNC output (active low - inverted in this firmware)

    ldi     reg_temp, PORTD_HSYNC_OUT_BM | PORTD_VSYNC_OUT_BM
    sts     PORTD_OUTCLR, reg_temp                  ; Default HSYNC/VSYNC out as inactive.
    sts     PORTD_DIRSET, reg_temp                  ; And they are outputs.

resync:
    rcall   sync_to_c1
    in      reg_temp, VPORTC_IN                     ; (1c)
    bst     reg_temp, PORTC_VSYNC_IN_PIN            ; (1c)
    bld     reg_hsync, PORTD_VSYNC_OUT_PIN          ; (1c)

    wait    AMIGA_SCANLINE_CYCLES-VGA_EARLY_START_CYCLES    ; The VGA output scanline starts 64 hires pixels earlier than the Amiga scanline.

mainloop:
    ; EVEN VGA SCANLINE
    out     VPORTD_OUT, reg_hsync                   ; (1c) Start hsync pulse.
    wait    HSYNC_CYCLES
    cbi     VPORTD_OUT, PORTD_HSYNC_OUT_PIN         ; (1c) End hsync pulse.

    wait    VGA_EARLY_START_CYCLES-1-HSYNC_CYCLES-1
    in      reg_temp, VPORTC_IN                     ; (1c)
    sbrs    reg_temp, PORTC_HSYNC_IN_PIN            ; (1c/2c) Make sure the Amiga is in HSYNC at this exact time.
    rjmp    resync                                  ; (2c) If not, go back and try to resync!
    bst     reg_temp, PORTC_VSYNC_IN_PIN            ; (1c) Replicate the vsync signal from input...
    bld     reg_hsync, PORTD_VSYNC_OUT_PIN          ; (1c) ...to output.
    wait    VGA_SCANLINE_CYCLES-1-HSYNC_CYCLES-1-(VGA_EARLY_START_CYCLES-1-HSYNC_CYCLES-1)-5

    ; ODD VGA SCANLINE
    sbi     VPORTD_OUT, PORTD_HSYNC_OUT_PIN         ; (1c) Start hsync pulse.
    wait    HSYNC_CYCLES
    cbi     VPORTD_OUT, PORTD_HSYNC_OUT_PIN         ; (1c) End hsync pulse.
    wait    VGA_SCANLINE_CYCLES-1-HSYNC_CYCLES-1-RJMP_CYCLES

    rjmp    mainloop

; Synchronize execution at a predictable phase relationship with _C1.
sync_to_c1:

sync_to_c1_wait_for_no_sync:                    ; Wait for HSYNC and VSYNC to both be inactive.
    sbic    VPORTC_IN, PORTC_HSYNC_IN_PIN       ; This will land us right at the start of the VSYNC back porch.
    rjmp    sync_to_c1_wait_for_no_sync
    sbic    VPORTC_IN, PORTC_VSYNC_IN_PIN
    rjmp    sync_to_c1_wait_for_no_sync

sync_to_c1_wait_for_hstart:                     ; Wait for HSYNC to be active (so that the rest of this maneuvre
    sbis    VPORTC_IN, PORTC_HSYNC_IN_PIN       ; doesn't overlap an interrupt).
    rjmp    sync_to_c1_wait_for_hstart

    ldi     reg_temp, SLPCTRL_SMODE_IDLE_gc | SLPCTRL_SEN_bm
    sts     SLPCTRL_CTRLA, reg_temp             ; Make sure sleep mode is IDLE.

    ldi     reg_temp, PORT_INVEN_bm | PORT_ISC_RISING_gc
    sts     PORTC_HSYNC_IN_PINCTRL, reg_temp    ; Enable rising flank interrupt for HSYNC (this is inverted).

    sbi     VPORTC_INTFLAGS, PORTC_HSYNC_IN_PIN ; Clear any existing interrupt flag.

sync_to_c1_wait_for_first_hsync_with_vsync:
    sei                                         ; Enable global interrupts so we can wake from sleep.
    sleep                                       ; Go to idle sleep, ensuring a predictable # cycles of reaction time
    sbic    VPORTC_IN, PORTC_VSYNC_IN_PIN       ; HSYNC happened. Are we also in VSYNC? If so, we're done.
    rjmp    sync_to_c1_wait_for_first_hsync_with_vsync

    ldi     reg_temp, PORT_INVEN_bm
    sts     PORTC_HSYNC_IN_PINCTRL, reg_temp    ; Disable rising flank interrupt for HSYNC.
    sts     SLPCTRL_CTRLA, reg_zero             ; Disable sleep.

    nop
    ret
