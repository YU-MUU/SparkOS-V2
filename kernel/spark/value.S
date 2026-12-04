// SparkOS V2：价值观底座（V3.8 的 +2 / −1，不累计）
//
// 每个动作只记一条"最近一次结果"：
//     补上了 +2
//     又欠一条 −1
// 选动作：
//     上次 +2 → 接着用
//     上次 −1 → 放下；没试过的先试；都试过则取第一个 +2 的
// 另记一个累计和，只用于打印，不参与选择。

.equ ACT_N, 4

.section .bss
.align 3
value_res:   .skip 8 * ACT_N
value_tried: .skip 8 * ACT_N
value_score: .skip 8
value_last:  .skip 8

.section .text
.global value_reset
value_reset:
    ldr x9, =value_res
    ldr x10, =value_tried
    mov w11, #0
    mov w12, #ACT_N
1:  str x11, [x9], #8
    str x11, [x10], #8
    subs w12, w12, #1
    b.ne 1b
    ldr x9, =value_score
    str x11, [x9]
    ldr x9, =value_last
    str x11, [x9]
    ret

// w0 = 动作号, w1 = 是否解决(1/0)
// 返回 w0 = 本次增量（+2 / −1）
.global value_record
value_record:
    cmp w0, #ACT_N
    b.hs 9f
    mov w4, w0
    mov w3, #-1
    cbnz w1, 1f
    b 2f
1:  mov w3, #2
2:  ldr x9, =value_res
    add x13, x9, w4, uxtw #3
    str w3, [x13]
    ldr x10, =value_tried
    mov w5, #1
    add x13, x10, w4, uxtw #3
    str w5, [x13]
    ldr x11, =value_score
    ldr w6, [x11]
    add w6, w6, w3
    str w6, [x11]
    ldr x12, =value_last
    str w4, [x12]
    mov w0, w3
9:  ret

// 返回 w0 = 应选的动作号
.global value_pick
value_pick:
    ldr x12, =value_last
    ldr w4, [x12]
    ldr x9, =value_res
    add x13, x9, w4, uxtw #3
    ldr w3, [x13]
    cmp w3, #2
    b.ne 2f
    mov w0, w4
    b 9f
2:  ldr x10, =value_tried
    mov w0, #0
3:  cmp w0, #ACT_N
    b.hs 4f
    add x13, x10, w0, uxtw #3
    ldr w5, [x13]
    cbz w5, 9f
    add w0, w0, #1
    b 3b
4:  mov w0, #0
5:  cmp w0, #ACT_N
    b.hs 6f
    add x13, x9, w0, uxtw #3
    ldr w5, [x13]
    cmp w5, #2
    b.eq 9f
    add w0, w0, #1
    b 5b
6:  mov w0, #0
9:  ret

// 演示：动作 0 成功两次、失败一次，然后换到动作 1
.global value_demo
value_demo:
    stp x29, x30, [sp, #-16]!
    bl value_reset
    mov w0, #0
    mov w1, #1
    bl value_record
    mov w0, #0
    mov w1, #1
    bl value_record
    mov w0, #0
    mov w1, #0
    bl value_record
    bl value_pick
    mov w19, w0                 // 第一次挑：应为 1
    mov w0, #1
    mov w1, #1
    bl value_record
    bl value_pick
    mov w20, w0                 // 再挑：仍为 1

    ldr x0, =msg_value
    bl puts
    ldr x9, =value_score
    ldr w0, [x9]
    bl putu
    ldr x0, =msg_vpick
    bl puts
    mov w0, w20
    bl putu
    ldr x0, =msg_vfirst
    bl puts
    mov w0, w19
    bl putu
    ldr x0, =newline_value
    bl puts
    ldp x29, x30, [sp], #16
    ret

.section .rodata
msg_value:   .asciz "V2 VALUE score="
msg_vpick:   .asciz " pick="
msg_vfirst:  .asciz " first="
newline_value: .asciz "\n"
