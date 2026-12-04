# V3.8 → SparkOS V2 覆盖对照

（对照 SparkAgent V3.8 的模块与内核现有实现，2026-12-04）

## 已搬

| V3.8 功能 | 内核位置 | 启动输出里的证据 |
|---|---|---|
| 精确比对、索引、缺口 | `judge.S` | `A=1 N=2 GAP=2 CLOSED=1` |
| 否定、平反、循环 | `v311.S` | `REAFF=1 CYCLE=1` |
| C 组、W 整体 | `v311.S` | `C=1 W=1` |
| 方向域 | `v311.S` | `D=45,30` |
| 候选集合预测 | `v311.S` | `PRED=1/1` |
| 问题账本 P1/P2 | `vars.S` | `P1=1 P2=4` |
| 变量、聚类、性质 | `vars.S` | `cluster=6 box=96,120 P=1011 SPOR=1 EXP=1` |
| 探针与检验动作 | `probe.S` | `test_prop` 被变量层调用 |
| 编码器（像素→16 单元×12 字节） | `judge.S: encode_units` | 循环里 `units=8` |
| 价值观 +2/−1 与动作选择 | `value.S` | `V1 VALUE score=5 pick=1 first=1` |
| 同类 / 同一个 / 冲突 | `identity.S` | `V1 IDENT KEQ=1 KNE=0 IEQ=1 INE=0 CONFLICT=1` |

## 没搬（按能不能搬分类）

### 已搬（固定表实现，V1.2.0）

| 功能 | 位置 | 启动输出 |
|---|---|---|
| 方法前提（NEEDS） | `judge.S: propose_methods` + `method_set_needs` | `V1 METHODS avail=2/3` |
| 合并假设 | `graph.S: merge_add / merge_negate / merge_find` | `comps=3 after_neg=4` |
| 引用连通块（subject） | `graph.S: uf_init / uf_find / uf_union / uf_components` | 同上 |
| 指针失效（refs） | `graph.S: ref_add / ref_latest / ref_stale` | `REF latest=2 stale=1` |
| 无目标探索 | `graph.S: explore_next` | `EXPLORE next=0,1,2` |
| 身份冲突（判定） | `graph.S: conflict_check`（同刻两处 → 否定合并） | `CONFLICT hit=1 comps=4` |
| 跨通道身份判定 | `identity.S: identity_decide`（视/听/触合判） | `V1 DECIDE 1,3,2,2` |

### 仍缺（只差硬件或调度）

| 功能 | 卡在哪 |
|---|---|
| 声库、反射发声 | 没有音频输出 |
| 多主体、共同指称 | 没有多核调度与共享内存 |

### 需要硬件或调度

| 功能 | 卡在哪 |
|---|---|
| 声库、反射发声 | 内核没有音频输出路径 |
| 多主体、共同指称 | 没有多核调度与共享内存 |
| 无目标探索 | 属于仿真层的策略，不是内核机制 |

## 建议顺序

```text
1  方法前提（小，纯查表）
2  跨通道身份（中，复用 identity.S 的两个函数）
3  合并假设与冲突（需要先定固定表大小）
```
