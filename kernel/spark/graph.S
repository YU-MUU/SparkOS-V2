// SparkOS V2：身份图与引用（V3.8 的四件事，固定表实现）
//
//   uf_*        引用连通块：未否定的合并连成的集合
//   merge_*     合并假设：一条 A 侧认识 + 状态（在 / 被否定）
//   ref_*       引用：同一 subject 的版本，解引用到最新，旧版本记为失效
//   explore_*   无目标探索：走过的不再走，返回下一个没去过的
//
// 全部用固定大小的表：16 个节点、16 条合并、16 条引用、16 个位置。
// 表满就返回 0，调用方自己决定怎么处理。

.equ GN, 16

.section .bss
.align 3
uf_parent:  .skip GN
uf_rank:    .skip GN
mg_a:       .skip GN
mg_b:       .skip GN
mg_state:   .skip GN          // 1 = 成立，0 = 被否定
mg_reason:  .skip GN
mg_n:       .skip 8
rf_subj:    .skip GN
rf_ver:     .skip GN
rf_n:       .skip 8
ex_seen:    .skip GN
ex_n:       .skip 8

.section .text
// ---------------------------------------------------------------- 并查集
.global uf_init
uf_init:
    mov x2, #0
    ldr x9, =uf_parent
    ldr x10, =uf_rank
1:  cmp x2, #GN
    b.hs 2f
    strb w2, [x9, x2]
    strb wzr, [x10, x2]
    add x2, x2, #1
    b 1b
2:  ret

// w0 = 节点 → w0 = 根
.global uf_find
uf_find:
    mov w2, w0
    ldr x9, =uf_parent
3:  add x10, x9, w2, uxtw
    ldrb w3, [x10]
    cmp w3, w2
    b.eq 4f
    add x11, x9, w3, uxtw
    ldrb w4, [x11]
    strb w4, [x10]              // 路径压缩
    mov w2, w4
    b 3b
4:  mov w0, w2
    ret

// w0, w1 → w0 = 1/0（是否合并了）
.global uf_union
uf_union:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov w19, w0
    mov w20, w1
    bl uf_find
    mov w19, w0
    mov w0, w20
    bl uf_find
    mov w20, w0
    cmp w19, w20
    b.eq 8f
    ldr x9, =uf_parent
    add x9, x9, w19, uxtw
    strb w20, [x9]
    mov w0, #1
    b 9f
8:  mov w0, #0
9:  ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// w0, w1 → 1/0
.global uf_same
uf_same:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov w19, w1
    bl uf_find
    mov w20, w0
    mov w0, w19
    bl uf_find
    cmp w0, w20
    cset w0, eq
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// w0 = 节点数 → w0 = 不同连通块数
.global uf_components
uf_components:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov x20, #0
    mov x21, #0                 // 计数
uc1:
    cmp w20, w19
    b.hs uc3
    mov w0, w20
    bl uf_find
    cmp w0, w20
    b.ne uc2
    add x21, x21, #1
uc2:
    add x20, x20, #1
    b uc1
uc3:
    mov w0, w21
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 合并假设
// w0=a, w1=b → w0=索引，失败 0 表示表满（索引从 1 开始）
.global merge_add
merge_add:
    ldr x9, =mg_n
    ldr x10, [x9]
    cmp x10, #GN
    b.hs 8f
    ldr x9, =mg_a
    strb w0, [x9, x10]
    ldr x9, =mg_b
    strb w1, [x9, x10]
    ldr x9, =mg_state
    mov w11, #1
    strb w11, [x9, x10]
    ldr x9, =mg_reason
    strb wzr, [x9, x10]
    add x10, x10, #1
    ldr x9, =mg_n
    str x10, [x9]
    mov w0, w10                 // 返回 1 起的索引
    ret
8:  mov w0, #0
    ret

// w0=索引, w1=理由号 → 否定这条合并（连通块随之断开）
.global merge_negate
merge_negate:
    cmp w0, #1
    b.lo 9f
    ldr x9, =mg_n
    ldr x10, [x9]
    cmp w10, w0
    b.lo 9f
    sub x11, x0, #1
    ldr x9, =mg_state
    strb wzr, [x9, x11]
    ldr x9, =mg_reason
    strb w1, [x9, x11]
9:  ret

// w0=a, w1=b → w0=成立中的那条合并的索引（没有则 0）
// 冲突检测的接口：找到了就交给 merge_negate
.global merge_find
merge_find:
    ldr x9, =mg_n
    ldr x10, [x9]
    ldr x11, =mg_a
    ldr x12, =mg_b
    ldr x13, =mg_state
    mov x14, #0
1:  cmp x14, x10
    b.hs 2f
    ldrb w15, [x13, x14]
    cbz w15, 1f
    ldrb w16, [x11, x14]
    cmp w16, w0
    b.ne 1f
    ldrb w16, [x12, x14]
    cmp w16, w1
    b.eq 3f
1: add x14, x14, #1
    b 1b
2:  mov w0, #0
    ret
3:  add w0, w14, #1
    ret

// 冲突判定：同一时刻、两个不同位置 → 否定那条合并
// w0=t_a, w1=t_b, w2=dx, w3=dy, w4=合并索引 → w0=1 表示判为冲突并已否定
.global conflict_check
conflict_check:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    cmp w0, w1
    b.ne 8f
    orr w5, w2, w3
    cbz w5, 8f
    mov w19, w4
    mov w0, w19
    mov w1, #1
    bl merge_negate
    mov w0, #1
    b 9f
8:  mov w0, #0
9:  ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// 按当前的成立状态重建连通块，返回不同块数
// w0=节点数
.global merge_components
merge_components:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    bl uf_init
    ldr x9, =mg_n
    ldr x22, [x9]
    mov x21, #0
mc1:
    cmp x21, x22
    b.hs mc3
    ldr x9, =mg_state
    ldrb w10, [x9, x21]
    cbz w10, mc2
    ldr x9, =mg_a
    ldrb w0, [x9, x21]
    ldr x9, =mg_b
    ldrb w1, [x9, x21]
    bl uf_union
mc2:
    add x21, x21, #1
    b mc1
mc3:
    mov w0, w19
    bl uf_components
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 引用
// w0=subject, w1=版本 → w0=1/0
.global ref_add
ref_add:
    ldr x9, =rf_n
    ldr x10, [x9]
    cmp x10, #GN
    b.hs 8f
    ldr x9, =rf_subj
    strb w0, [x9, x10]
    ldr x9, =rf_ver
    strb w1, [x9, x10]
    add x10, x10, #1
    ldr x9, =rf_n
    str x10, [x9]
    mov w0, #1
    ret
8:  mov w0, #0
    ret

// w0=subject → w0=最新版本（没有则 0）
.global ref_latest
ref_latest:
    ldr x9, =rf_n
    ldr x10, [x9]
    ldr x11, =rf_subj
    ldr x12, =rf_ver
    mov w13, #0
    mov x14, #0
1:  cmp x14, x10
    b.hs 2f
    add x15, x11, x14
    ldrb w16, [x15]
    cmp w16, w0
    b.ne rn
    add x15, x12, x14
    ldrb w16, [x15]
    cmp w16, w13
    b.le rn
    mov w13, w16
rn: add x14, x14, #1
    b 1b
2:  mov w0, w13
    ret

// w0=subject, w1=版本 → 1 表示这个版本已经不是最新的（失效）
.global ref_stale
ref_stale:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov w19, w1
    bl ref_latest
    cmp w0, w19
    cset w0, ne
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------------------------------------------------------------- 无目标探索
// w0=位置数 → w0=下一个没去过的位置（都去过返回 -1），并标记为已去
.global explore_next
explore_next:
    ldr x9, =ex_seen
    mov x10, #0
1:  cmp w10, w0
    b.hs 2f
    add x11, x9, w10, uxtw
    ldrb w12, [x11]
    cbnz w12, en
    mov w12, #1
    strb w12, [x11]
    mov w0, w10
    b 3f
en: add w10, w10, #1
    b 1b
2:  mov w0, #-1
3:  ret

// ---------------------------------------------------------------- 演示
.global graph_demo
graph_demo:
    stp x29, x30, [sp, #-16]!
    // 三条合并：(0,1) (1,2) (3,4)，然后否定 (1,2)
    mov w0, #0
    mov w1, #1
    bl merge_add
    mov w0, #1
    mov w1, #2
    bl merge_add
    mov w19, w0                 // 第二条的索引
    mov w0, #3
    mov w1, #4
    bl merge_add
    mov w0, #6
    bl merge_components
    mov w20, w0                 // 否定前：3 块（012 / 34 / 5）
    mov w0, w19
    mov w1, #7
    bl merge_negate
    mov w0, #6
    bl merge_components
    mov w21, w0                 // 否定后：4 块（01 / 2 / 34 / 5）

    // 引用：subject 5 有版本 1 和 2，版本 1 应失效
    mov w0, #5
    mov w1, #1
    bl ref_add
    mov w0, #5
    mov w1, #2
    bl ref_add
    mov w0, #5
    bl ref_latest
    mov w22, w0                 // 2
    mov w0, #5
    mov w1, #1
    bl ref_stale
    mov w23, w0                 // 1

    // 探索：第一次 0，第二次 1，第三次 2
    mov w0, #4
    bl explore_next
    mov w24, w0
    mov w0, #4
    bl explore_next
    mov w25, w0
    mov w0, #4
    bl explore_next
    mov w26, w0

    ldr x0, =msg_merge
    bl puts
    mov w0, w20
    bl putu
    ldr x0, =msg_after
    bl puts
    mov w0, w21
    bl putu
    ldr x0, =msg_ref
    bl puts
    mov w0, w22
    bl putu
    ldr x0, =msg_stale
    bl puts
    mov w0, w23
    bl putu
    ldr x0, =msg_ex
    bl puts
    mov w0, w24
    bl putu
    ldr x0, =comma
    bl puts
    mov w0, w25
    bl putu
    ldr x0, =comma
    bl puts
    mov w0, w26
    bl putu
    ldr x0, =newline_g
    bl puts

    // 冲突：同一时刻两处 → 否定合并
    mov w0, #2
    mov w1, #3
    bl merge_add
    mov w19, w0
    mov w0, #5
    mov w1, #5
    mov w2, #3
    mov w3, #0
    mov w4, w19
    bl conflict_check
    mov w20, w0
    mov w0, #6
    bl merge_components
    mov w21, w0
    ldr x0, =msg_conf
    bl puts
    mov w0, w20
    bl putu
    ldr x0, =msg_confcomps
    bl puts
    mov w0, w21
    bl putu
    ldr x0, =newline_g
    bl puts
    ldp x29, x30, [sp], #16
    ret

.section .rodata
msg_merge: .asciz "V2 MERGE comps="
msg_after: .asciz " after_neg="
msg_ref:   .asciz " REF latest="
msg_stale: .asciz " stale="
msg_ex:    .asciz " EXPLORE next="
comma:     .asciz ","
newline_g: .asciz "\n"
msg_conf: .asciz "V2 CONFLICT hit="
msg_confcomps: .asciz " comps="
