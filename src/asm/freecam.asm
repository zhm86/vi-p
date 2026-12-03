; GTA VI (PPSA38500 v01.002.001) Camera-left nudge
; Shortcut: R3 + D-pad Left
; Build: nasm -f bin -o freecam.bin freecam.asm

; H_PAD detects the shortcut edge and requests a one-time camera pan.
; H_CAM applies it once to the camera frame and global camera position.

bits 64
%ifndef CAVE
%define CAVE 0x8F6B000
%endif
org CAVE
%define RVA(x) ($$ + (x) - CAVE)

%define PAD0      0xE063630
%define PAD_NEXT  0xE064D48
%define GCAM      0xD826970
%define S         0xE7C7E00

%define RET_PAD   0x840F87A
%define RET_CAM   0xA79B53

%define ST_PREV     0x00          ; u32 held bits last frame
%define ST_PENDING  0x04          ; u32 one-shot nudge pending

%define B_NUDGE  0x8400          ; R3 + D-pad Left

; ---- H_PAD: rax rcx rdx rsi rdi r8-r11 and xmm0-xmm15 are free
pad_hook:
        lea     rsi, [rel RVA(S)]
        lea     rdi, [rel RVA(PAD0)]

        mov     r8d, [rdi+0x30]
        mov     r9d, [rsi+ST_PREV]
        mov     [rsi+ST_PREV], r8d

        mov     eax, r8d
        and     eax, B_NUDGE
        cmp     eax, B_NUDGE
        jne     .out

        mov     eax, r9d
        and     eax, B_NUDGE
        cmp     eax, B_NUDGE
        je      .out                ; shortcut was already held

        mov     dword [rsi+ST_PENDING], 1

.out:
        mov     rdi, [rel RVA(PAD_NEXT)]
        jmp     RVA(RET_PAD)

; ---- H_CAM: move the camera 0.5 metres to its left, once per shortcut press
cam_hook:
        push    rax
        push    rsi

        lea     rsi, [rel RVA(S)]
        cmp     dword [rsi+ST_PENDING], 0
        je      .original

        mov     dword [rsi+ST_PENDING], 0

        ; xmm1 = -0.5; position += right * -0.5, preserving w
        mov     r10d, __float32__(-0.5)
        vmovd   xmm1, r10d

        vmovss  xmm0, [rbp-0xe80]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rbp-0xe50]
        vmovss  [rbp-0xe50], xmm0

        vmovss  xmm0, [rbp-0xe7c]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rbp-0xe4c]
        vmovss  [rbp-0xe4c], xmm0

        vmovss  xmm0, [rbp-0xe78]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rbp-0xe48]
        vmovss  [rbp-0xe48], xmm0

        vmovss  xmm0, [rel RVA(GCAM+0x00)]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rel RVA(GCAM+0x30)]
        vmovss  [rel RVA(GCAM+0x30)], xmm0

        vmovss  xmm0, [rel RVA(GCAM+0x04)]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rel RVA(GCAM+0x34)]
        vmovss  [rel RVA(GCAM+0x34)], xmm0

        vmovss  xmm0, [rel RVA(GCAM+0x08)]
        vmulss  xmm0, xmm0, xmm1
        vaddss  xmm0, xmm0, [rel RVA(GCAM+0x38)]
        vmovss  [rel RVA(GCAM+0x38)], xmm0

.original:
        pop     rsi
        pop     rax
        lea     r14, [rbp-0xe80]
        jmp     RVA(RET_CAM)
