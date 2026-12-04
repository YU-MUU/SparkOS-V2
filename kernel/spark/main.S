// SparkOS V2：纯净版启动主流程。
//
// 只保留判定层与 V3.11 机制：
//   judge.S   Ard 内字节比对、索引、缺口、R 区
//   v311.S    可撤销的否定、C 组/W 整体、方向域、问题账本、候选集合
//
// 没有对象模型、没有 UQ、没有传感器环、没有行为调度。
// 目标：能在真机上电后通过串口看到这段输出。

.equ UNIT_LEN, 16

.global s4_unified
s4_unified:
    stp x29, x30, [sp, #-16]!

    ldr x0, =msg_boot
    bl puts

    // ---- 判定层：三次比对 ----
    // t=0 陌生 → 缺口
    ldr x0, =unit_a
    mov x1, #UNIT_LEN
    mov w2, #1
    mov w3, #0
    bl ard_judge
    mov w0, #1
    mov w1, #1
    mov w2, #0
    mov w3, #0
    bl r_rec

    // t=1 同一份数据 → 匹配，关闭缺口
    ldr x0, =unit_a
    mov x1, #UNIT_LEN
    mov w2, #1
    mov w3, #1
    bl ard_judge
    mov w0, #2
    mov w1, #1
    mov w2, #0
    mov w3, #1
    bl r_rec

    // t=2 另一种数据 → 新缺口
    ldr x0, =unit_b
    mov x1, #UNIT_LEN
    mov w2, #1
    mov w3, #2
    bl ard_judge
    mov w0, #1
    mov w1, #2
    mov w2, #0
    mov w3, #2
    bl r_rec

    // ---- 跨区链接：同一时刻画面与声音 ----
    ldr x0, =audio_s
    mov x1, #8
    mov w2, #0
    mov w3, #0
    bl ard2_add
    mov w11, w0
    ldr x0, =unit_a
    mov x1, #UNIT_LEN
    mov w2, #1
    mov w3, #0
    bl ard2_add
    mov w1, w11
    mov w2, #0
    bl xlink

    // ---- 打印判定计数 ----
    ldr x0, =msg_judge
    bl puts
    ldr x9, =a_idx_n
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_n
    bl puts
    ldr x9, =n_idx_n
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_gap
    bl puts
    ldr x9, =gap_n
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_closed
    bl puts
    ldr x9, =gap_closed
    ldr x0, [x9]
    bl putu
    ldr x0, =newline_main
    bl puts

    // ---- V3.11 机制 ----
    bl v311_demo

    // ---- 传感器循环：每拍轮询一次，有数据就判定 ----
    bl sensor_init_all
    bl actuator_init_all
    ldr x9, =gap_n
    ldr w22, [x9]               // 循环前的缺口数
    mov x19, #0                 // tick
    mov x20, #0                 // 有数据的拍数
    mov x21, #0                 // 判定次数
1:  cmp x19, #8
    b.hs 2f
    ldr x0, =sens_buf
    mov w1, #64
    bl sensor_poll
    cbz w0, 3f
    add x20, x20, #1
    ldr x0, =sens_buf
    mov w1, #12
    mov w2, #1
    mov w3, w19
    bl ard_judge
    add x21, x21, #1
3:  add x19, x19, #1
    b 1b

2:  // 执行器：两条命令
    mov w0, #40
    bl actuator_write
    mov w0, #-40
    bl actuator_write

    ldr x0, =msg_loop
    bl puts
    mov x0, x19
    bl putu
    ldr x0, =msg_reads
    bl puts
    mov x0, x20
    bl putu
    ldr x0, =msg_units
    bl puts
    mov x0, x21
    bl putu
    ldr x0, =msg_gaps
    bl puts
    ldr x9, =gap_n
    ldr w10, [x9]
    sub x0, x10, x22
    bl putu
    ldr x0, =msg_act
    bl puts
    ldr x9, =track_n
    ldr x0, [x9]
    bl putu
    ldr x0, =newline_main
    bl puts

    bl vars_demo

    // ---- V3.8：价值观底座与同类/同一个 ----
    bl value_demo
    bl identity_demo
    bl graph_demo
    bl method_demo

    ldr x0, =msg_done
    bl puts

1:  wfi
    b 1b

    ldp x29, x30, [sp], #16
    ret

.section .rodata
msg_boot:    .asciz "SparkOS V2\n"
msg_judge:   .asciz "V2 JUDGE A="
msg_n:       .asciz " N="
msg_gap:     .asciz " GAP="
msg_closed:  .asciz " CLOSED="
msg_done:    .asciz "V2 done\n"
msg_loop:    .asciz "V2 LOOP ticks="
msg_reads:   .asciz " reads="
msg_units:   .asciz " units="
msg_gaps:    .asciz " gaps="
msg_act:     .asciz " ACT="
newline_main: .asciz "\n"

.section .bss
.align 3
sens_buf: .skip 64
unit_a:   .skip UNIT_LEN
unit_b:   .skip UNIT_LEN
audio_s:  .skip 8

.section .text
// 启动时把测试数据填进 bss
.global v1_fill
v1_fill:
    ldr x9, =unit_a
    mov w10, #0x11111111
    mov w11, #4
1:  str w10, [x9], #4
    subs w11, w11, #1
    b.ne 1b
    ldr x9, =unit_b
    mov w10, #0x22222222
    mov w11, #4
2:  str w10, [x9], #4
    subs w11, w11, #1
    b.ne 2b
    ldr x9, =audio_s
    mov w10, #0x33333333
    str w10, [x9]
    str w10, [x9, #4]
    ret

// ---------------------------------------------------------------- 兼容表
// judge.S 里的缺口记录用这几个表；V1 只保留它们，不再带对象模型。
.section .bss
.align 3
.global an_n
an_n:       .skip 8
.global an_ground
an_ground:  .skip 8
.global an_zone
an_zone:    .skip 8
.global an_kind
an_kind:    .skip 8
.global an_active
an_active:  .skip 8

.section .text
// 定时器中断：V1 不调度，只把中断吃掉
.global s2_irq_handler
s2_irq_handler:
    ret
