; GTA VI (PPSA38500 v01.002.001) Camera Left Shift: R3 + D-pad Left = shift camera left.
; Build: nasm -f bin -o freecam.bin freecam.asm (bytes go to RVA CAVE; XML address = RVA + 0x400000)
;
; On R3 + Left (edge detect): camera_pos -= camera_right * SHIFT_DISTANCE
; No free movement, no look, no speed control. One press = one shift.

bits 64
%ifndef CAVE
%define CAVE 0x8F6B000
%endif
org CAVE
%define RVA(x) ($$ + (x) - CAVE)

; CP3 src, dst: copy x y z (12 bytes) of S+src to [dst], w of dst kept (uses rax)
%macro CP3 2
 mov rax, [rsi+%1]
 mov [%2], rax
 mov eax, [rsi+%1+8]
 mov [%2+8], eax
%endmacro

%define PAD0 0xE063630
%define PAD_NEXT 0xE064D48
%define GCAM 0xD826970
%define S 0xE7C7E00

%define RET_PAD 0x840F87A
%define RET_CAM 0xA79B53

; S layout (minimal)
%define ST_ON      0x00 ; u32 shift active flag
%define ST_PREV    0x04 ; u32 held bits last frame
%define ST_NPAD    0x08 ; u32 H_PAD hits
%define ST_NCAM    0x0C ; u32 H_CAM hits
%define ST_NCAMON  0x10 ; u32 H_CAM hits while shifted
%define ST_SUPP    0x14 ; u32 suppress pad input until released
%define ST_POS     0x20 ; shifted position xyz
%define ST_RIGHT   0x30 ; camera right vector xyz
%define ST_NTOG    0x68 ; u32 toggle count (payload reads for notification)
%define ST_TMP     0x70 ; f32 scratch for distance

%define B_TOGGLE 0x8400 ; R3 (0x400) + Left (0x8000)
%define DISTANCE 2.0    ; metres to shift left per press

; ---- H_PAD
pad_hook:
 lea rsi, [rel RVA(S)]
 lea rdi, [rel RVA(PAD0)]
 inc dword [rsi+ST_NPAD]

 mov r8d, [rdi+0x30]       ; held now
 mov r9d, [rsi+ST_PREV]    ; held last frame
 mov [rsi+ST_PREV], r8d

 ; edge detect: R3+Left pressed this frame (not held last frame)
 mov eax, r8d
 and eax, B_TOGGLE
 cmp eax, B_TOGGLE
 jne .out
 mov eax, r9d
 and eax, B_TOGGLE
 cmp eax, B_TOGGLE
 je .out                   ; still held = ignore

 ; ---- trigger: shift camera left ----
 inc dword [rsi+ST_NTOG]
 mov dword [rsi+ST_ON], 1

 ; store distance constant
 mov dword [rsi+ST_TMP], __float32__(DISTANCE)

 ; read game camera right vector (GCAM+0x00..0x08) -> ST_RIGHT
 vmovss xmm0, [rel RVA(GCAM+0x00)]
 vmovss [rsi+ST_RIGHT+0], xmm0
 vmovss xmm0, [rel RVA(GCAM+0x04)]
 vmovss [rsi+ST_RIGHT+4], xmm0
 vmovss xmm0, [rel RVA(GCAM+0x08)]
 vmovss [rsi+ST_RIGHT+8], xmm0

 ; read game camera position (GCAM+0x30..0x38) -> ST_POS
 vmovss xmm0, [rel RVA(GCAM+0x30)]
 vmovss [rsi+ST_POS+0], xmm0
 vmovss xmm0, [rel RVA(GCAM+0x34)]
 vmovss [rsi+ST_POS+4], xmm0
 vmovss xmm0, [rel RVA(GCAM+0x38)]
 vmovss [rsi+ST_POS+8], xmm0

 ; pos.x -= right.x * distance
 vmovss xmm0, [rsi+ST_RIGHT+0]
 vmulss xmm0, xmm0, [rsi+ST_TMP]
 vsubss xmm1, [rsi+ST_POS+0], xmm0
 vmovss [rsi+ST_POS+0], xmm1

 ; pos.y -= right.y * distance
 vmovss xmm0, [rsi+ST_RIGHT+4]
 vmulss xmm0, xmm0, [rsi+ST_TMP]
 vsubss xmm1, [rsi+ST_POS+4], xmm0
 vmovss [rsi+ST_POS+4], xmm1

 ; pos.z -= right.z * distance
 vmovss xmm0, [rsi+ST_RIGHT+8]
 vmulss xmm0, xmm0, [rsi+ST_TMP]
 vsubss xmm1, [rsi+ST_POS+8], xmm0
 vmovss [rsi+ST_POS+8], xmm1

.out:
 mov rdi, [rel RVA(PAD_NEXT)]
 jmp RVA(RET_PAD)

; ---- H_CAM
cam_hook:
 push rax
 push rsi
 lea rsi, [rel RVA(S)]
 inc dword [rsi+ST_NCAM]
 cmp dword [rsi+ST_ON], 0
 je .o
 inc dword [rsi+ST_NCAMON]

 ; write shifted position to stack camFrame and global game camera
 CP3 ST_POS, rbp-0xe50
 CP3 ST_POS, rel RVA(GCAM+0x30)

 ; keep orientation from game cam (so camera doesn't snap to weird angles)
 CP3 ST_RIGHT, rbp-0xe80
 CP3 ST_RIGHT, rel RVA(GCAM+0x00)

.o:
 pop rsi
 pop rax
 lea r14, [rbp-0xe80]
 jmp RVA(RET_CAM)
