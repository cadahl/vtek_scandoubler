; -------------------------
;  VTek ScanDoubler Rev. 2
;     VERDANDI firmware
;  (c)2026 VTek/Carl Ådahl
; -------------------------
; Helper definitions and macros

; Get the address of a label in program memory, mapped to a data address.
; Probably only works on specific series like Dx where program flash is
; directly mapped.
#define PM(x) ((x * 2) + MAPPED_PROGMEM_START)

; Set convenient equs with _PIN, _BM and _PINCTRL for a named GPIO pin.
#define DECLARE_PIN(port, name, n) \
    .equ port##_##name##_PIN      = (n) \
    .equ port##_##name##_BM       = (1 << (n)) \
    .equ port##_##name##_PINCTRL  = port##_PIN##n##CTRL

; Set convenient equs with _BIT and _BM for a named flag.
#define DECLARE_FLAG(field, name, n) \
    .equ field##_##name##_BIT      = (n) \
    .equ field##_##name##_BM       = (1 << (n))

.equ CALL_CYCLES = 3
.equ RCALL_CYCLES = 2
.equ RET_CYCLES = 4
.equ RJMP_CYCLES = 2

.macro rept_rcall
.if (@0) >= 32
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rept_rcall  (@0)-32, @1
.elif (@0) >= 16
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rept_rcall  (@0)-16, @1
.elif (@0) >= 8
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rept_rcall  (@0)-8, @1
.elif (@0) >= 4
    rcall       @1
    rcall       @1
    rcall       @1
    rcall       @1
    rept_rcall  (@0)-4, @1
.elif (@0) >= 2
    rcall       @1
    rcall       @1
    rept_rcall  (@0)-2, @1
.elif (@0) >= 1
    rcall       @1
.endif
.endm

.macro rept_m
.if (@0) >= 32
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    rept_m  (@0)-32, @1
.elif (@0) >= 16
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    rept_m  (@0)-16, @1
.elif (@0) >= 8
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    @1
    rept_m  (@0)-8, @1
.elif (@0) >= 4
    @1
    @1
    @1
    @1
    rept_m  (@0)-4, @1
.elif (@0) >= 2
    @1
    @1
    rept_m  (@0)-2, @1
.elif (@0) >= 1
    @1
.endif
.endm

; Generate an efficient NOP sequence for the specified exact nr of cycles.
.macro wait
    ; Args:
    ;	Number of cycles to wait.
    ; Clobbers:
    ;   reg_temp
.if (@0) < 0
    .error "Negative wait"
.endif
.if ((@0) / 12) > 255
    wait(255*3)
    wait(255*3)
    wait(255*3)
    wait(255*3)
    wait((@0)-(255*12))
.elif ((@0) / 6) > 255
    wait(255*3)
    wait(255*3)
    wait((@0)-(255*6))
.elif ((@0) / 3) > 255
    wait(255*3)
    wait((@0)-(255*3))
.else
.if (@0) >= 3
    ldi     reg_temp, (@0) / 3	; (1c)
waitloop:
    dec     reg_temp            ; (1c)
    brne    waitloop            ; (2c/1c)
.endif
.if ((@0) % 3) > 0
    nop                         ; (1c)
.endif
.if ((@0) % 3) > 1
    nop                         ; (1c)
.endif
.endif
.endm
