; --------------------
;   VTek ScanDoubler
;  MAINBOARD FIRMWARE
;  (c)2026 Carl Ådahl
; --------------------

.nolist
.include "AVR32DD32def.inc"
.list

.include "helpers.inc"

;#define DBG_TX_ENABLE
#define ENABLE_OSD1

.equ CROP_LEFT                  = 0 ; 31
.equ CROP_RIGHT                 = 0 ; 13

.def reg_zero                   = r0
.def reg_flags                  = r1
.ifdef DBG_TX_ENABLE
.def reg_dbg_tx_rp              = r2
.def reg_dbg_tx_wp              = r3
.endif
.def reg_osd_timer              = r2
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
.def reg_addr_l                 = r30
.def reg_addr_h                 = r31

DECLARE_PIN(PORTA, OSD1, 4)             ; USART TX in MSPI mode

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
.include "fmem.inc"

reset:
    cli

    clr     reg_zero
    clr     reg_flags
    clr     reg_line_h

    rcall   fmem_init

    ldi     reg_temp, PORTF_STRHSTART_BM | PORTF_STREQU_BM | PORTF_STRVSTART_BM | PORTF_STRLONG_BM
    sts     PORTF_DIRCLR, reg_temp                  ; Strobe pins are inputs.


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

    call    sync_to_cck

    rcall   cfg_init

#ifdef DBG_TX_ENABLE
    rcall   dbg_tx_init
#endif

#ifdef ENABLE_OSD1
    rcall   osd1_init
#endif

    rjmp    measure

measure_msg:
    .db "MEASURE", 13, 10, 0
ntsc_msg:
    .db "NTSC", 13, 10, 0, 0
pal_msg:
    .db "PAL", 13, 10, 0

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

.include "measure.inc"
.include "osd.inc"
.include "ntsc.inc"
.include "pal.inc"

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

font_prealign:
.org (font_prealign + 4095) & 0xFFF000
font:
    .include "font.inc"
