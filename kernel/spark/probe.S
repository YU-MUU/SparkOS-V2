// SparkOS V2：把"检验"做成真的动作。
//
// 检验不是记一个理由码，而是：
//   通过执行器发命令
//   通过传感器读回数据
//   用读回的字节算出"动没动"
//
// 没有硬件时，pattern 驱动会给出数据，所以整条链路现在就能跑通；
// 接上摄像头和电机后，同样的代码会真的去动、真的去看。

.equ FRAME_BYTES, 12

// ---------------------------------------------------------------- 运动探测
// 读一次传感器，和上一次比较，返回带符号的运动量（-127..127）
// w0 = 有符号运动量
.global probe_motion
probe_motion:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!

    ldr x0, =probe_buf
    mov w1, #FRAME_BYTES
    bl sensor_poll
    cbz w0, 9f                  // 没数据 → 运动量 0

    ldr x9, =probe_buf
    ldr x10, =probe_prev
    mov x11, #0                 // 总和
    mov x12, #0                 // 下标
1:  cmp x12, #FRAME_BYTES
    b.hs 3f
    ldrb w13, [x9, x12]
    ldrb w14, [x10, x12]
    sub w13, w13, w14
    add x11, x11, w13, sxtb
    strb w13, [x10, x12]        // 保存为下一次的基准
    add x12, x12, #1
    b 1b
3:  // 除以 12，限幅到 ±127
    mov w15, #12
    sdiv w11, w11, w15
    cmp w11, #127
    b.le 4f
    mov w11, #127
4:  cmn w11, #127
    b.ge 5f
    mov w11, #-127
5:  mov w0, w11
    b 8f
9:  mov w0, #0
8:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 检验
// w0 = 性质（0 动别的东西 / 1 挡路 / 2 推人 / 3 自移）
// 返回 w0 = 1 是 / 0 否
.global test_prop
test_prop:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    mov w19, w0                 // 性质
    mov x20, #0                 // 累计运动量
    mov x21, #0                 // 轮数
    mov x22, #0                 // 正负都见过？

    // 性质决定命令：挡路要往前走，其余站着
    mov w10, #0
    cmp w19, #1
    b.ne 1f
    mov w10, #1
1:  mov w0, w10
    bl actuator_write

    // 跑 12 拍（自移观察 20 拍）；上限放 callee-saved，probe 会改 x9
    mov x23, #12
    cmp w19, #3
    b.ne 2f
    mov x23, #20
2:  cmp x21, x23
    b.hs 5f
    bl probe_motion
    // 累计绝对值与符号
    mov w11, w0
    cmp w11, #0
    b.ge 3f
    neg w11, w11
    mov w12, #2                 // 负
    b 4f
3:  mov w12, #1                 // 正（或零）
4:  add x20, x20, x11
    cmp w19, #3
    b.ne 41f
    cmp w11, #0
    b.eq 41f
    orr w22, w22, w12
41: add x21, x21, #1
    b 2b

5:  // 判读
    mov w0, #0
    cmp w19, #1
    b.ne 6f
    cmp x20, #0                 // 命令前进却测不到运动 → 被挡
    b.ne 9f
    mov w0, #1
    b 9f
6:  cmp w19, #3
    b.ne 7f
    cmp w22, #3                 // 正负都见过 → 对方在动
    b.ne 9f
    mov w0, #1
    b 9f
7:  cmp x20, #0                 // 其余：有运动 → 是
    b.eq 9f
    mov w0, #1
9:  ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

.section .bss
.align 3
probe_buf:  .skip 64
probe_prev: .skip 64
