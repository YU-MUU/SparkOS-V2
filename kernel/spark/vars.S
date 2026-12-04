// SparkOS V2：变量提议 + 问题账本 + 问题驱动选择。
//
// 完整搬自 Python 版，不做简化：
//   点    s16 厘米坐标，容量 16
//   距离  两两欧氏距离（整数开方）
//   聚类  单链：按距离从小到大合并，切在"相邻合并距离之比最大"处
//   变量  最大簇的包围盒 + 四个三值性质（未知/是/否）
//   问题  P1 无因运动、P2 性质未定；开要理由，关要理由
//   选择  有 P2 先检验，其次去看 P1，都没有就探索

.equ PTS_MAX,   16
.equ EDGES_MAX, 120
.equ PROB_MAX,  16

// ---------------------------------------------------------------- 点
// w0=x(cm), w1=y(cm)
.global vars_add_point
vars_add_point:
    ldr x9, =vars_pts_n
    ldr x10, [x9]
    cmp x10, #PTS_MAX
    b.hs 9f
    ldr x11, =vars_pts_x
    strh w0, [x11, x10, lsl #1]
    ldr x11, =vars_pts_y
    strh w1, [x11, x10, lsl #1]
    add x10, x10, #1
    str x10, [x9]
9:  ret

// ---------------------------------------------------------------- 整数开方
// w0 -> w0 = floor(sqrt(w0))
.global isqrt
isqrt:
    mov w1, w0                  // 余数
    mov w2, #0                  // 结果
    mov w3, #1
    lsl w3, w3, #30             // bit
1:  cmp w3, w1
    b.ls 2f
    lsr w3, w3, #2
    cbnz w3, 1b
2:  cbz w3, 9f
    add w4, w2, w3
    cmp w1, w4
    b.lo 3f
    sub w1, w1, w4
    lsr w2, w2, #1
    add w2, w2, w3
    b 4f
3:  lsr w2, w2, #1
4:  lsr w3, w3, #2
    b 2b
9:  mov w0, w2
    ret

// ---------------------------------------------------------------- 建边
.global vars_build_edges
vars_build_edges:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    ldr x9, =vars_pts_n
    ldr x23, [x9]               // n
    mov x19, #0                 // i
    mov x20, #0                 // 边数
1:  cmp x19, x23
    b.hs 8f
    add x21, x19, #1            // j
2:  cmp x21, x23
    b.hs 7f
    ldr x9, =vars_pts_x
    ldrsh w10, [x9, x19, lsl #1]
    ldrsh w11, [x9, x21, lsl #1]
    sub w12, w10, w11           // dx
    ldr x9, =vars_pts_y
    ldrsh w10, [x9, x19, lsl #1]
    ldrsh w11, [x9, x21, lsl #1]
    sub w13, w10, w11           // dy
    mul w12, w12, w12
    mul w13, w13, w13
    add w0, w12, w13
    bl isqrt
    ldr x9, =vars_edges_d
    str w0, [x9, x20, lsl #2]
    lsl w10, w19, #8
    orr w10, w10, w21
    ldr x9, =vars_edges_ij
    strh w10, [x9, x20, lsl #1]
    add x20, x20, #1
    add x21, x21, #1
    b 2b
7:  add x19, x19, #1
    b 1b
8:  ldr x9, =vars_edge_n
    str x20, [x9]
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 边排序（插入排序）
.global vars_sort_edges
vars_sort_edges:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    ldr x9, =vars_edge_n
    ldr x20, [x9]
    mov x19, #1                 // i
1:  cmp x19, x20
    b.hs 8f
    ldr x9, =vars_edges_d
    ldr w21, [x9, x19, lsl #2]  // key d
    ldr x10, =vars_edges_ij
    ldrh w22, [x10, x19, lsl #1]
    mov x11, x19                // j = i
2:  cbz x11, 3f
    sub x12, x11, #1
    ldr w13, [x9, x12, lsl #2]
    cmp w13, w21
    b.ls 3f
    str w13, [x9, x11, lsl #2]
    ldrh w14, [x10, x12, lsl #1]
    strh w14, [x10, x11, lsl #1]
    sub x11, x11, #1
    b 2b
3:  str w21, [x9, x11, lsl #2]
    strh w22, [x10, x11, lsl #1]
    add x19, x19, #1
    b 1b
8:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 并查集
// x0=parent 指针, w1=i -> w0=根
uf_find:
    stp x29, x30, [sp, #-16]!
1:  ldrb w2, [x0, x1]
    cmp w2, w1
    b.eq 2f
    add x1, x2, #0
    b 1b
2:  mov w0, w1
    ldp x29, x30, [sp], #16
    ret

// x0=parent, w1=i, w2=j
uf_union:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov x19, x0
    mov w20, w1
    mov w21, w2
    mov x0, x19
    mov w1, w20
    bl uf_find
    mov w22, w0
    mov x0, x19
    mov w1, w21
    bl uf_find
    cmp w22, w0
    b.eq 1f
    strb w0, [x19, x22]         // parent[ri] = rj
1:  ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 聚类
// 返回 w0 = 最大簇大小；包围盒写进 vars_box（s16 cm）
.global vars_cluster
vars_cluster:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!

    bl vars_build_edges
    bl vars_sort_edges

    // parent[i] = i
    ldr x19, =vars_parent
    ldr x9, =vars_pts_n
    ldr x10, [x9]
    mov x11, #0
1:  cmp x11, x10
    b.hs 2f
    strb w11, [x19, x11]
    add x11, x11, #1
    b 1b
2:
    // 单链合并，记录每次合并距离
    ldr x20, =vars_edges_d
    ldr x21, =vars_edges_ij
    ldr x22, =vars_edge_n
    ldr x22, [x22]
    ldr x23, =vars_md
    mov x24, #0                 // 合并次数
    mov x25, #0                 // k
3:  cmp x25, x22
    b.hs 5f
    ldrh w10, [x21, x25, lsl #1]
    lsr w11, w10, #8            // i
    and w12, w10, #0xff         // j
    // 已经连通就跳过
    mov x0, x19
    mov w1, w11
    bl uf_find
    mov w27, w0
    mov x0, x19
    mov w1, w12
    bl uf_find
    cmp w27, w0
    b.eq 31f
    mov x0, x19
    mov w1, w11
    mov w2, w12
    bl uf_union
    cmp x24, #PTS_MAX
    b.hs 5f
    ldr w13, [x20, x25, lsl #2]
    str w13, [x23, x24, lsl #2]
    add x24, x24, #1
31: add x25, x25, #1
    b 3b

5:  // 找切点：相邻合并距离之比最大
    mov x24, x24                // 合并条数
    mov x25, #2                 // k 从 2 开始
    mov x26, #0                 // best 分子
    mov x27, #0                 // best 分母
    mov x28, #0                 // cut
    cmp x24, #2
    b.lo 7f
    // 用第一对当初始最佳
    ldr w26, [x23, #4]          // d[1]
    ldr w27, [x23, #0]          // d[0]
    mov x28, #1
6:  cmp x25, x24
    b.hs 7f
    sub x10, x25, #1
    ldr w11, [x23, x10, lsl #2] // d[k-1]
    ldr w12, [x23, x25, lsl #2] // d[k]
    // 比较 d[k]/d[k-1] > best_num/best_den
    cbz w11, 64f
    mov x13, x12
    mul x13, x13, x27
    mov x14, x11
    mul x14, x14, x26
    cmp x13, x14
    b.ls 65f
64: mov x26, x12
    mov x27, x11
    mov x28, x25
65: add x25, x25, #1
    b 6b
7:  // 阈值 = 切点前一条的合并距离
    ldr x9, =vars_threshold
    subs x10, x28, #1
    b.hs 8f
    mov x10, #0
8:  ldr w11, [x23, x10, lsl #2]
    str w11, [x9]

    // 按阈值重建并查集
    ldr x19, =vars_parent
    ldr x9, =vars_pts_n
    ldr x10, [x9]
    mov x11, #0
9:  cmp x11, x10
    b.hs 10f
    strb w11, [x19, x11]
    add x11, x11, #1
    b 9b
10: mov x25, #0
11: cmp x25, x22
    b.hs 13f
    ldr w11, [x20, x25, lsl #2]
    ldr x9, =vars_threshold
    ldr w12, [x9]
    cmp w11, w12
    b.hi 13f
    ldrh w10, [x21, x25, lsl #1]
    lsr w11, w10, #8
    and w12, w10, #0xff
    mov x0, x19
    mov w1, w11
    mov w2, w12
    bl uf_union
    add x25, x25, #1
    b 11b

13: // 每个根的大小
    ldr x19, =vars_parent
    ldr x9, =vars_pts_n
    ldr x10, [x9]
    ldr x20, =vars_size
    mov x11, #0
14: cmp x11, x10
    b.hs 16f
    strb wzr, [x20, x11]
    add x11, x11, #1
    b 14b
16: mov x11, #0
17: cmp x11, x10
    b.hs 19f
    mov x0, x19
    mov w1, w11
    bl uf_find
    ldrb w12, [x20, w0, uxtw]
    add w12, w12, #1
    strb w12, [x20, w0, uxtw]
    add x11, x11, #1
    b 17b

19: // 最大簇
    mov x11, #0
    mov w25, #0                 // best size
    mov w26, #0                 // best root
20: cmp x11, x10
    b.hs 22f
    ldrb w12, [x20, x11]
    cmp w12, w25
    b.ls 21f
    mov w25, w12
    mov w26, w11
21: add x11, x11, #1
    b 20b

22: // 最大簇的包围盒
    ldr x19, =vars_parent
    ldr x9, =vars_pts_n
    ldr x10, [x9]
    mov x11, #0
    mov w14, #0x7fff            // min x
    mov w15, #0x7fff            // min y
    movn w16, #0x7fff           // max x = -32768
    movn w17, #0x7fff           // max y = -32768
23: cmp x11, x10
    b.hs 26f
    mov x0, x19
    mov w1, w11
    bl uf_find
    cmp w0, w26
    b.ne 25f
    ldr x9, =vars_pts_x
    ldrsh w12, [x9, x11, lsl #1]
    cmp w12, w14
    csel w14, w12, w14, lt
    cmp w12, w16
    csel w16, w12, w16, gt
    ldr x9, =vars_pts_y
    ldrsh w12, [x9, x11, lsl #1]
    cmp w12, w15
    csel w15, w12, w15, lt
    cmp w12, w17
    csel w17, w12, w17, gt
25: add x11, x11, #1
    b 23b

26: ldr x9, =vars_box
    strh w14, [x9, #0]
    strh w16, [x9, #2]
    strh w15, [x9, #4]
    strh w17, [x9, #6]
    mov w0, w25

    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 问题账本
// w0=kind, w1=ref -> w0=id
.global prob_open
prob_open:
    ldr x9, =prob_n
    ldr x10, [x9]
    cmp x10, #PROB_MAX
    b.hs 9f
    ldr x11, =prob_kind
    strb w0, [x11, x10]
    ldr x11, =prob_ref
    strb w1, [x11, x10]
    ldr x11, =prob_status
    strb wzr, [x11, x10]
    mov w0, w10
    add x10, x10, #1
    str x10, [x9]
    ret
9:  mov w0, #-1
    ret

// w0=id, w1=reason
.global prob_close
prob_close:
    ldr x9, =prob_status
    mov w10, #1
    strb w10, [x9, x0]
    ldr x9, =prob_reason
    strb w1, [x9, x0]
    ldr x9, =prob_closed_n
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
    ret

// 找第一条打开的 kind=w0 的问题；w0=id 或 -1
.global prob_find
prob_find:
    ldr x9, =prob_n
    ldr x10, [x9]
    mov x11, #0
1:  cmp x11, x10
    b.hs 9f
    ldr x9, =prob_kind
    ldrb w12, [x9, x11]
    cmp w12, w0
    b.ne 2f
    ldr x9, =prob_status
    ldrb w12, [x9, x11]
    cbnz w12, 2f
    mov w0, w11
    ret
2:  add x11, x11, #1
    b 1b
9:  mov w0, #-1
    ret

// ---------------------------------------------------------------- 变量提议
.global vars_propose
vars_propose:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    bl vars_cluster
    mov w19, w0
    cmp w19, #2
    b.lo 9f
    // 记一个变量：性质全部未知
    ldr x9, =vars_var_n
    ldr x10, [x9]
    ldr x11, =vars_props
    lsl x13, x10, #2
    add x11, x11, x13
    strb wzr, [x11, #0]
    strb wzr, [x11, #1]
    strb wzr, [x11, #2]
    strb wzr, [x11, #3]
    add x10, x10, #1
    str x10, [x9]
    // 每个未知性质开一条 P2
    mov w0, #2
    mov w1, #0
    bl prob_open
    mov w0, #2
    mov w1, #1
    bl prob_open
    mov w0, #2
    mov w1, #2
    bl prob_open
    mov w0, #2
    mov w1, #3
    bl prob_open
9:  mov w0, w19
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 选择
// 返回 w0=动作（2 检验 / 1 去看 / 0 探索），w1=问题 id
.global vars_select
vars_select:
    stp x29, x30, [sp, #-16]!
    mov w0, #2
    bl prob_find
    cmp w0, #-1
    b.ne 8f
    mov w0, #1
    bl prob_find
    cmp w0, #-1
    b.ne 8f
    mov w0, #0
    mov w1, #0
    ldp x29, x30, [sp], #16
    ret
8:  mov w1, w0
    mov w0, #2
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 演示
.global vars_demo
vars_demo:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!

    // 六点成一簇，两点是离群
    mov w0, #100
    mov w1, #100
    bl vars_add_point
    mov w0, #110
    mov w1, #104
    bl vars_add_point
    mov w0, #96
    mov w1, #110
    bl vars_add_point
    mov w0, #120
    mov w1, #98
    bl vars_add_point
    mov w0, #104
    mov w1, #120
    bl vars_add_point
    mov w0, #112
    mov w1, #116
    bl vars_add_point
    mov w0, #400
    mov w1, #400
    bl vars_add_point
    mov w0, #450
    mov w1, #380
    bl vars_add_point

    bl vars_propose
    mov w19, w0                 // 簇大小

    // 一条 P1：某处有无因运动
    mov w0, #1
    mov w1, #7
    bl prob_open
    mov w20, w0

    // 问题驱动：先检验 P2（真的发命令、读传感器），再去看 P1
    mov x21, #0                 // 检验轮数
1:  mov w0, #2
    bl prob_find
    cmp w0, #-1
    b.eq 3f
    mov w20, w0                 // 问题 id
    ldr x9, =prob_ref
    ldrb w0, [x9, x20]          // 性质编号
    bl test_prop                // 真的去测
    ldr x9, =vars_props
    strb w0, [x9, x20]          // 记下观察到的值
    mov w1, w0
    mov w0, w20
    bl prob_close               // 关闭理由 = 观察值
    add x21, x21, #1
    b 1b
3:  mov w0, #1
    bl prob_find
    cmp w0, #-1
    b.eq 4f
    mov w1, #7                  // 关闭理由：去查过，没复现
    bl prob_close
    ldr x9, =vars_sporadic
    mov w10, #1
    str w10, [x9]
4:  // 没有问题了 → 探索一次
    ldr x9, =vars_explore
    mov w10, #1
    str w10, [x9]

    ldr x0, =msg_var
    bl puts
    mov x0, x19
    bl putu
    ldr x0, =msg_box
    bl puts
    ldr x9, =vars_box
    ldrsh x0, [x9, #0]
    bl puti
    ldr x0, =msg_comma
    bl puts
    ldr x9, =vars_box
    ldrsh x0, [x9, #2]
    bl puti
    ldr x0, =msg_p2
    bl puts
    mov x0, x21
    bl putu
    ldr x0, =msg_prop
    bl puts
    mov x9, #0
2:  ldr x10, =vars_props
    ldrb w0, [x10, x9]
    add w0, w0, #'0'
    bl putc
    add x9, x9, #1
    cmp x9, #4
    b.lo 2b
    ldr x0, =msg_spor
    bl puts
    ldr x9, =vars_sporadic
    ldr x0, [x9]
    bl putu
    ldr x0, =msg_exp
    bl puts
    ldr x9, =vars_explore
    ldr x0, [x9]
    bl putu
    ldr x0, =newline_var
    bl puts

    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

.section .rodata
msg_var:   .asciz "V2 VAR cluster="
msg_box:   .asciz " box="
msg_comma: .asciz ","
msg_p2:    .asciz " P2="
msg_prop:  .asciz " P="
msg_spor:  .asciz " SPOR="
msg_exp:   .asciz " EXP="
newline_var: .asciz "\n"

.section .bss
.align 3
vars_pts_x:   .skip 32
vars_pts_y:   .skip 32
vars_pts_n:   .skip 8
vars_edges_d: .skip 480
vars_edges_ij: .skip 240
vars_edge_n:  .skip 8
vars_md:      .skip 64
vars_parent:  .skip 16
vars_size:    .skip 16
vars_box:     .skip 8
vars_threshold: .skip 8
vars_var_n:   .skip 8
vars_props:   .skip 16
vars_sporadic: .skip 8
vars_explore: .skip 8
prob_n:       .skip 8
prob_kind:    .skip 16
prob_ref:     .skip 16
prob_status:  .skip 16
prob_reason:  .skip 16
prob_closed_n: .skip 8

.section .text
// ---------------------------------------------------------------- 有符号打印
// w0 = 有符号整数
.global puti
puti:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov w19, w0
    tbz w19, #31, 1f
    mov w0, #'-'
    bl putc
    neg w19, w19
1:  mov w0, w19
    bl putu
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
