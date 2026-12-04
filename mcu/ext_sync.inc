; -------------------------
;  VTek ScanDoubler Rev. 1
;     DUBLINA firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; A clock initially in phase with CCK, used for synchronizing MCU execution
; with arbitrary external signals that we poll - e.g. the strobes from the GAL.
;
; It is assumed that such polling loops take 3 cycles per iteration, the signal
; being sampled during one of them.
;
; After such a polling loop (e.g. detecting a rising edge), MCU execution is
; randomly offset by 0, 1 or 2 cycles relative to the external signal edge.
;
; We want a predictable offset.
;
; To eliminate the randomness, we use two timers:
; TCB0 continuously counts 0, 1, 2, 0, 1, 2, ... on MCU clocks (f_CCK * 8).
; TCA0 is set up as the clock source for TCB0.
; TCA0 is started by using CCK going high.
; Synchronization involves a second loop where we poll for TCB_CNT=0.

    .cseg
ext_sync_init:
    ldi     reg_temp, 2
    sts     TCB0_CCMP, reg_temp

    ldi     reg_temp, TCB_CNTMODE_INT_gc
    sts     TCB0_CTRLB, reg_temp

    sts     TCB0_CNTL, reg_zero
    sts     TCB0_CNTH, reg_zero

    ldi     reg_temp, TCB_ENABLE_bm
    sts     TCB0_CTRLA, reg_temp
    ret

; After an external signal has been polled in a loop taking 3 cycles per
; iteration, invoking this macro will align execution a FIXED nr of
; clocks after the rising edge of the signal.
.macro ext_sync_now
ext_sync_now_loop:
    lds     reg_temp, TCB0_CNT      ; (2c) This loop takes 5 cycles and will
    tst     reg_temp                ; (1c) eventually find that TCB0_CNT = 0.
    brne    ext_sync_now_loop       ; (2c/1c) This means we are synced.
.endm
