// SparkOS V2：同类 / 同一个（V3.8 的三条关系里的两条）
//
//   same_kind        外观字节相等      → 是不是同一种东西
//   same_individual  方向变化序列相等  → 是不是同一个
// 两者不一致时：不同类却同一个，才算冲突。

.section .rodata
.align 3
id_a:    .byte 1,2,3,4, 1,2,3,4, 1,2,3,4, 1,2,3,4
id_b:    .byte 9,9,9,9, 9,9,9,9, 9,9,9,9, 9,9,9,9
seq_1:   .byte 1,0, 1,0, 1,0, 1,0
seq_2:   .byte 0xff,0, 0xff,0, 0xff,0, 0xff,0

.section .text
// x0 = a, x1 = b, w2 = 长度 → w0 = 1/0
.global same_kind
same_kind:
    mov x3, #0
    cbz w2, 8f
1:  ldrb w4, [x0, x3]
    ldrb w5, [x1, x3]
    cmp w4, w5
    b.ne 9f
    add x3, x3, #1
    cmp w3, w2
    b.lo 1b
8:  mov w0, #1
    ret
9:  mov w0, #0
    ret

// 方向变化序列：每个字节一个符号位
.global same_individual
same_individual:
    mov x3, #0
    cbz w2, 8f
1:  ldrb w4, [x0, x3]
    ldrb w5, [x1, x3]
    cmp w4, w5
    b.ne 9f
    add x3, x3, #1
    cmp w3, w2
    b.lo 1b
8:  mov w0, #1
    ret
9:  mov w0, #0
    ret

// 跨通道身份：视/听/触合起来判
// w0=同类(0/1), w1=轨迹同一个(0/1), w2=听觉(0无/1同/2异), w3=触觉(0/1/2)
// 返回 w0: 0 说不清 / 1 同一个 / 2 不同 / 3 冲突（不同类却同一个）
.global identity_decide
identity_decide:
    cmp w2, #2
    b.eq 2f
    cmp w3, #2
    b.eq 2f
    cmp w2, #1
    b.eq 1f
    cmp w3, #1
    b.eq 1f
    cmp w1, #1
    b.eq 1f
    cmp w1, #0
    b.eq 2f
    mov w0, #0
    ret
1:  cbz w0, 3f
    mov w0, #1
    ret
2:  mov w0, #2
    ret
3:  mov w0, #3
    ret

.global identity_demo
identity_demo:
    stp x29, x30, [sp, #-16]!
    ldr x0, =id_a
    ldr x1, =id_a
    mov w2, #16
    bl same_kind
    mov w19, w0                 // 同类：相同
    ldr x0, =id_a
    ldr x1, =id_b
    mov w2, #16
    bl same_kind
    mov w20, w0                 // 同类：不同
    ldr x0, =seq_1
    ldr x1, =seq_1
    mov w2, #8
    bl same_individual
    mov w21, w0                 // 同一个：序列相同
    ldr x0, =seq_1
    ldr x1, =seq_2
    mov w2, #8
    bl same_individual
    mov w22, w0                 // 同一个：序列相反
    // 冲突：不同类（w20==0）却同一个（w21==1）
    mov w23, #0
    cbnz w20, 1f
    cbz w21, 1f
    mov w23, #1
1:
    ldr x0, =msg_ident
    bl puts
    mov w0, w19
    bl putu
    ldr x0, =msg_kne
    bl puts
    mov w0, w20
    bl putu
    ldr x0, =msg_ieq
    bl puts
    mov w0, w21
    bl putu
    ldr x0, =msg_ine
    bl puts
    mov w0, w22
    bl putu
    ldr x0, =msg_conf
    bl puts
    mov w0, w23
    bl putu
    ldr x0, =newline_ident
    bl puts

    // 跨通道：四种情形
    mov w0, #1
    mov w1, #1
    mov w2, #1
    mov w3, #0
    bl identity_decide
    mov w24, w0                 // 全一致 → 1
    mov w0, #0
    mov w1, #1
    mov w2, #0
    mov w3, #0
    bl identity_decide
    mov w25, w0                 // 不同类却同一个 → 3
    mov w0, #1
    mov w1, #0
    mov w2, #2
    mov w3, #0
    bl identity_decide
    mov w26, w0                 // 听觉否定 → 2
    mov w0, #1
    mov w1, #0
    mov w2, #0
    mov w3, #0
    bl identity_decide
    mov w27, w0                 // 只剩外观 → 0
    ldr x0, =msg_dec
    bl puts
    mov w0, w24
    bl putu
    ldr x0, =comma_i
    bl puts
    mov w0, w25
    bl putu
    ldr x0, =comma_i
    bl puts
    mov w0, w26
    bl putu
    ldr x0, =comma_i
    bl puts
    mov w0, w27
    bl putu
    ldr x0, =newline_ident
    bl puts
    ldp x29, x30, [sp], #16
    ret

.section .rodata
msg_ident: .asciz "V2 IDENT KEQ="
msg_kne:   .asciz " KNE="
msg_ieq:   .asciz " IEQ="
msg_ine:   .asciz " INE="
msg_conf:  .asciz " CONFLICT="
newline_ident: .asciz "\n"
msg_dec: .asciz "V2 DECIDE "
comma_i: .asciz ","
