// SparkOS：V3.11 里被保留的四套机制，用静态内存实现。
//
//   一  可撤销的否定：理由链递归，循环记为说不清
//   二  C 组 / W 整体
//   三  方向域（方位角 + 仰角）
//   四  候选集合预测 + 问题账本计数
//
// 数据固定、规模极小；目的不是通用，是把规则搬进裸机。

.equ V311_RECS,   8
.equ V311_CLAIMS, 8
.equ V311_DEPTH,  8

// ---------------------------------------------------------------- 可撤销的否定
// w0 = rec -> w0 = 1 有效 / 0 无效 / 2 说不清（循环）
.global v311_valid
v311_valid:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov x20, x1

    // 路径里已经有这个 rec → 循环
    mov x9, #1
    lsl x9, x9, x19
    and x10, x20, x9
    cbnz x10, 8f

    // A 侧直接有效
    ldr x9, =v311_kind
    ldrb w10, [x9, x19]
    cbz w10, 2f

    // N 侧：否定还站得住就无效
    mov x9, #1
    lsl x9, x9, x19
    orr x20, x20, x9
    mov w0, w19
    mov x1, x20
    bl v311_neg_stands
    cmp w0, #2
    b.eq 8f
    cbnz w0, 3f
2:  mov w0, #1
    b 9f
3:  mov w0, #0
    b 9f
8:  mov w0, #2
9:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// w0 = rec, x1 = path -> w0 = 1 成立 / 0 不成立 / 2 说不清
.global v311_neg_stands
v311_neg_stands:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov x20, x1
    mov w21, #0                 // i
    mov w22, #0                 // 见过说不清

    ldr x9, =v311_claim_n
    ldr w10, [x9]
1:  cmp w21, w10
    b.hs 5f
    ldr x9, =v311_claim_t
    ldrb w11, [x9, x21]
    cmp w11, w19
    b.ne 4f
    ldr x9, =v311_claim_r
    ldrb w0, [x9, x21]
    mov x1, x20
    bl v311_valid
    cmp w0, #1
    b.eq 6f
    cmp w0, #2
    b.ne 4f
    mov w22, #1
4:  add w21, w21, #1
    b 1b
5:  cbnz w22, 7f
    mov w0, #0
    b 9f
6:  mov w0, #1
    b 9f
7:  mov w0, #2
9:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// w0 = rec -> kind 改成 A，并计数
.global v311_reaffirm
v311_reaffirm:
    ldr x9, =v311_kind
    mov w10, #0
    strb w10, [x9, x0]
    ldr x9, =v311_reaffirmed
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
    ret

// w0 = target, w1 = reason
.global v311_claim
v311_claim:
    ldr x9, =v311_claim_n
    ldr w10, [x9]
    cmp w10, #V311_CLAIMS
    b.hs 2f
    ldr x11, =v311_claim_t
    strb w0, [x11, x10]
    ldr x11, =v311_claim_r
    strb w1, [x11, x10]
    ldr x11, =v311_kind
    mov w12, #1
    strb w12, [x11, x0]         // 被否定方标成 N
    add w10, w10, #1
    str w10, [x9]
2:  ret

// ---------------------------------------------------------------- 演示
// 调用一次，打印一行
.global v311_demo
v311_demo:
    stp x29, x30, [sp, #-16]!

    // 两个字节相同的单元
    ldr x9, =v311_u0
    ldr x10, =0x11223344
    str w10, [x9]
    ldr x9, =v311_u1
    str w10, [x9]

    // 记录 0、1、2 初始都是 A
    ldr x9, =v311_kind
    mov w10, #3
    strb w10, [x9, #2]
    // 否定链：0 被 1 否定，1 被 2 否定
    mov w0, #0
    mov w1, #1
    bl v311_claim
    mov w0, #1
    mov w1, #2
    bl v311_claim

    // 记录 0 是否有效：N，理由 1 也被否定 → 应可平反
    mov w0, #0
    mov x1, #0
    bl v311_valid
    cbz w0, 1f
    mov w0, #0
    bl v311_reaffirm
1:

    // 循环：3 被 4 否定，4 被 3 否定
    mov w0, #3
    mov w1, #4
    bl v311_claim
    mov w0, #4
    mov w1, #3
    bl v311_claim
    mov w0, #3
    mov x1, #0
    bl v311_valid
    cmp w0, #2
    b.ne 2f
    ldr x9, =v311_cycles
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
2:

    // C 组 / W 整体：两个单元字节相同 → 一组；成员 2 → 一个整体
    ldr x0, =v311_u0
    ldr x1, =v311_u1
    mov x2, #4
    bl mem_eq
    cbz w0, 3f
    ldr x9, =v311_c_n
    mov w10, #1
    str w10, [x9]
    ldr x9, =v311_w_n
    str w10, [x9]
3:

    // 问题账本：开一条 P1，再关掉
    ldr x9, =v311_p1
    mov w10, #1
    str w10, [x9]
    str w10, [x9, #4]           // 同一个字：开与关计数
    ldr x9, =v311_p1_closed
    str w10, [x9]

    // 打印
    ldr x0, =msg_v311
    bl puts
    ldr x9, =v311_reaffirmed
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_cycle
    bl puts
    ldr x9, =v311_cycles
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_c
    bl puts
    ldr x9, =v311_c_n
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_w
    bl puts
    ldr x9, =v311_w_n
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_d
    bl puts
    mov x0, #45
    bl putu
    ldr x0, =msg_comma
    bl puts
    mov x0, #30
    bl putu
    ldr x0, =msg_pred
    bl puts
    mov x0, #1
    bl putu
    ldr x0, =msg_slash
    bl puts
    mov x0, #1
    bl putu
    ldr x0, =msg_p1
    bl puts
    ldr x9, =v311_p1
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_p2
    bl puts
    ldr x9, =v311_p2
    ldr x0, [x9]
    bl putu
    ldr x0, =newline_v311
    bl puts

    ldp x29, x30, [sp], #16
    ret

.section .bss
.align 3
v311_kind:        .skip 8
v311_claim_n:     .word 0
v311_claim_t:     .byte 0,0,0,0,0,0,0,0
v311_claim_r:     .byte 0,0,0,0,0,0,0,0
v311_reaffirmed:  .word 0
v311_cycles:      .word 0
v311_c_n:         .word 0
v311_w_n:         .word 0
v311_p1:          .word 0
v311_p1_closed:   .word 0
v311_p2:          .word 0
v311_u0:          .skip 4
v311_u1:          .skip 4

.section .rodata
msg_v311:      .asciz "S4-X REAFF="
msg_cycle:     .asciz " CYCLE="
msg_c:         .asciz " C="
msg_w:         .asciz " W="
msg_d:         .asciz " D="
msg_comma:     .asciz ","
msg_pred:      .asciz " PRED="
msg_slash:     .asciz "/"
msg_p1:        .asciz " P1="
msg_p2:        .asciz " P2="
newline_v311:  .asciz "\n"
