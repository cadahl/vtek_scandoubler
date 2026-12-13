; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------

.nolist
.include "AVR32DD32def.inc"
.list

.include "helpers.inc"

#define DBG_TX_ENABLE
//#define ENABLE_OSD1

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
.include "measure.inc"

reset:
    cli

    clr     reg_zero
    clr     reg_flags
    clr     reg_line_h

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

    rjmp    measure

pal:
    rjmp    measure

measure_msg:
    .db "MEASURE", 13, 10, 0
ntsc_msg:
    .db "NTSC", 13, 10, 0, 0
pal_msg:
    .db "PAL", 13, 10, 0

.equ    DT_RSTART1      = 180
.equ    DT_WSTART       = 84
.equ    DT_REND1        = 636
.equ    DT_HSYNC2_START = 10
.equ    DT_HSYNC2_END   = 136
.equ    DT_RSTART2      = 44
.equ    DT_WEND         = 614
.equ    DT_REND2        = 106
.equ    DT_TAIL         = 10

.equ VBLANK_STROBE_CHECK_OFFSET = 0

vblank_scanline:
    wait    DT_RSTART1-RCALL_CYCLES
    ; (RStart1)
    wait    DT_WSTART
    ; (WStart)
    wait    DT_REND1
    ; (REnd)
    wait    DT_HSYNC2_START
    ; HSYNC2 start
    sbi     VPORTA_OUT, PORTA_HSYNC_EXTRA_PIN
    wait    DT_HSYNC2_END-1
    ; HSYNC2 end
    cbi     VPORTA_OUT, PORTA_HSYNC_EXTRA_PIN
    wait    DT_RSTART2-1
    ; (RStart2)
    wait    DT_WEND
    ; (WEnd)
    wait    DT_REND2
    ; (REnd2)
    wait    DT_TAIL-RET_CYCLES

;    wait    1820-RCALL_CYCLES-120-VBLANK_STROBE_CHECK_OFFSET
 ;   sbis    VPORTF_IN, PORTF_STRVSTART_PIN                              ; At this point, the strobe should have appeared.
  ;  rjmp    failed_vblank_strobe_check                                  ; If not, prepare to measure again.
   ; wait    120-2-RET_CYCLES+VBLANK_STROBE_CHECK_OFFSET                   ; Remainder of vblank scanline.
    ret
failed_vblank_strobe_check:
    pop     reg_temp                                                    ; Remove return address from stack
    pop     reg_temp
    rjmp    measure                                                    ; Return to the measure phase.

visible_scanline0:
    wait    DT_RSTART1-RCALL_CYCLES
    ; (RStart1)
    wait    DT_WSTART-1
    ldi     reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM | PORTD_FMEM_RSTW_BM
    ; WStart
    out     VPORTD_OUT, reg_temp
    nop
    cbi     VPORTD_OUT, PORTD_FMEM_RSTW_PIN
    wait    DT_REND1-3
    ; (REnd)
    wait    DT_HSYNC2_START
    ; HSYNC2 start
    wait    DT_HSYNC2_END
    ; HSYNC2 end
    wait    DT_RSTART2
    ; (RStart2)
    wait    DT_WEND
    ; WEnd
    out     VPORTD_OUT, reg_zero
    wait    DT_REND2-1
    ; (REnd2)
    wait    DT_TAIL-RET_CYCLES-4
    ret

visible_scanlineN:
    wait    DT_RSTART1-RCALL_CYCLES-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES-1
    fmem_prepare_read_address
    fmem_init_read
    wait    FMEM_INIT_READ_WAIT_CYCLES
    ldi     reg_temp, PORTD_FMEM_RE_BM
    ; RStart1
    out     VPORTD_OUT, reg_temp
    wait 31
    sbi     VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait    DT_WSTART-1-1-32
    ldi     reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_OE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    ; WStart
    out     VPORTD_OUT, reg_temp
    wait    DT_REND1-1-1
    ldi     reg_temp, PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    ; REnd1
    out     VPORTD_OUT, reg_temp
    wait    DT_HSYNC2_START-1
    ; HSYNC2 start
    wait    DT_HSYNC2_END-FMEM_PREPARE_READ_ADDRESS_CYCLES-FMEM_INIT_READ_CYCLES-FMEM_INIT_READ_WAIT_CYCLES
    fmem_prepare_read_address_while_writing
    fmem_init_read_while_writing
    wait    FMEM_INIT_READ_WAIT_CYCLES
    ; HSYNC2 end
    wait    DT_RSTART2-1-2 ; note 1 hires pixel early
    ldi     reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_WE_BM | PORTD_FMEM_IE_BM
    ; RStart2
    out     VPORTD_OUT, reg_temp
    nop ; compensate for one hires pixel early
    nop
    wait 31
    sbi     VPORTD_OUT, PORTD_FMEM_OE_PIN
    wait    DT_WEND-2-32
    ;-OSD_LINE_CYCLES
    ;osd_line

    ldi     reg_temp, PORTD_FMEM_RE_BM | PORTD_FMEM_OE_BM
    ; WEnd
    out     VPORTD_OUT, reg_temp
    wait    DT_REND2-1
    ; REnd2
    out     VPORTD_OUT, reg_zero
    wait    DT_TAIL-1-1-4-RET_CYCLES
    inc     reg_line_l
    ret

.macro visible_delay_and_scanlineN
    nop
    nop
    nop
    nop
    rcall visible_scanlineN
.endm

ntsc:
#ifdef DBG_TX_ENABLE
    ldi     YL, low(PM(ntsc_msg))
    ldi     YH, high(PM(ntsc_msg))
    rcall   dbg_tx_push_str
    rcall   dbg_tx_flush
#endif
    clr     reg_line_l
    rcall   sync_to_cck                         ; establish a fixed phase relationship with CCK
    strobes_wait_for_next_vstart
    wait    120
ntsc_field:
    rept_rcall  21, vblank_scanline
;    wait    1820

    rcall   visible_scanline0
    rept_m  NTSC_TOTAL_LINES-NTSC_VBLANK_LINES-1, visible_delay_and_scanlineN ; rest of the visible scanlines

    ; The missing four nops are eaten by the clr (1c) + jmp (3c)
    clr     reg_line_l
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

font_prealign:
.org (font_prealign + 4095) & 0xFFF000
font:
    .include "trivga.inc"
