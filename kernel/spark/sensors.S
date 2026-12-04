// SparkOS V2：通用传感器 / 执行器接口。
//
// 驱动表每项三项：名字、init、read。
//   read(x0=buf, w1=cap) -> w0=写入字节数（0 表示这一拍没有数据）
// 执行器表每项三项：名字、init、write。
//   write(w0=命令) -> 无返回
//
// 想接 CSI 摄像头或履带，只需要在这两张表里加一行，
// 并实现自己的 init/read 或 init/write。内核其余部分不改。

.include "board.inc"

.equ SENS_MAX,    4
.equ ACT_MAX,     4

// ---------------------------------------------------------------- 传感器
.global sensor_init_all
sensor_init_all:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, #0
    ldr x20, =sensor_n
    ldr x20, [x20]
1:  cmp x19, x20
    b.hs 9f
    mov x9, #24
    mul x10, x19, x9
    ldr x9, =sensor_tab
    add x9, x9, x10
    ldr x0, [x9, #8]
    cbz x0, 2f
    blr x0
2:  add x19, x19, #1
    b 1b
9:  ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// x0=buf, w1=cap -> w0=总字节数
.global sensor_poll
sensor_poll:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    mov x19, x0                 // buf
    mov w20, w1                 // cap
    mov w21, #0                 // 已写
    mov x22, #0                 // 驱动序号
    ldr x9, =sensor_n
    ldr x23, [x9]               // 驱动数（不能用 x10，下面要拿它算偏移）
1:  cmp x22, x23
    b.hs 8f
    mov x9, #24
    mul x10, x22, x9
    ldr x9, =sensor_tab
    add x9, x9, x10
    ldr x11, [x9, #16]
    cbz x11, 7f
    add x0, x19, x21
    sub w1, w20, w21
    cbz w1, 8f
    blr x11
    add w21, w21, w0
7:  add x22, x22, #1
    b 1b
8:  mov w0, w21
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// 空驱动：没有数据
sensor_null_init:
    ret
sensor_null_read:
    mov w0, #0
    ret

// 测试图案：每次 12 字节，后 4 字节在两值之间交替
sensor_pattern_init:
    ldr x9, =pattern_phase
    mov w10, #0
    str w10, [x9]
    ret
sensor_pattern_read:
    cmp w1, #12
    b.lo 2f
    mov w9, #0
    mov w10, #0x11
1:  strb w10, [x0, x9]
    add w9, w9, #1
    cmp w9, #8
    b.lo 1b
    ldr x11, =pattern_phase
    ldr w12, [x11]
    and w13, w12, #1
    mov w10, #0x22
    cbz w13, 3f
    mov w10, #0x33
3:  strb w10, [x0, #8]
    strb w10, [x0, #9]
    strb w10, [x0, #10]
    strb w10, [x0, #11]
    add w12, w12, #1
    str w12, [x11]
    mov w0, #12
    ret
2:  mov w0, #0
    ret

// 串口接收：有字节就取一个
sensor_uart_init:
    ret
sensor_uart_read:
    ldr x9, =UART_BASE
    ldr w10, [x9, #0x18]        // FR
    tbnz w10, #4, 2f            // RXFE
    // V1 不消费串口输入：读到就丢掉，返回 0 字节
    ldr w0, [x9]
2:  mov w0, #0
    ret

// ---------------------------------------------------------------- 执行器
.global actuator_init_all
actuator_init_all:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, #0
    ldr x20, =actuator_n
    ldr x20, [x20]
1:  cmp x19, x20
    b.hs 9f
    mov x9, #24
    mul x10, x19, x9
    ldr x9, =actuator_tab
    add x9, x9, x10
    ldr x0, [x9, #8]
    cbz x0, 2f
    blr x0
2:  add x19, x19, #1
    b 1b
9:  ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// w0 = 命令
.global actuator_write
actuator_write:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov x20, #0
    ldr x9, =actuator_n
    ldr x21, [x9]
1:  cmp x20, x21
    b.hs 9f
    mov x9, #24
    mul x10, x20, x9
    ldr x9, =actuator_tab
    add x9, x9, x10
    ldr x11, [x9, #16]
    cbz x11, 2f
    mov w0, w19
    blr x11
2:  add x20, x20, #1
    b 1b
9:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

actuator_null_init:
    ret
actuator_null_write:
    ret

// 履带桩：只记录最后一条命令，真机上换成写 PWM
actuator_track_init:
    ret
actuator_track_write:
    ldr x9, =track_last
    str w0, [x9]
    ldr x9, =track_n
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
    ret

// ---------------------------------------------------------------- 表
.section .rodata
name_null:     .asciz "null"
name_pattern:  .asciz "pattern"
name_uart:     .asciz "uart"
name_track:    .asciz "track"

.section .bss
.align 3
pattern_phase: .skip 8
.global track_n
track_n:       .skip 8
track_last:    .skip 8

.section .rodata
.align 3
sensor_tab:
    .quad name_null,    sensor_null_init,    sensor_null_read
    .quad name_pattern, sensor_pattern_init, sensor_pattern_read
    .quad name_uart,    sensor_uart_init,    sensor_uart_read
sensor_n:   .quad 3

actuator_tab:
    .quad name_null,  actuator_null_init,  actuator_null_write
    .quad name_track, actuator_track_init, actuator_track_write
actuator_n: .quad 2
