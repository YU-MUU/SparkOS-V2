# V2.0.0 — conflict detection and cross-channel identity

The two remaining items that did not need memory or hardware are in.

## `graph.S: conflict_check`

```text
w0=t_a, w1=t_b, w2=dx, w3=dy, w4=merge index
same time and different position -> negate that merge, return 1
```

```text
V1 CONFLICT hit=1 comps=4
```

## `identity.S: identity_decide`

```text
inputs   same kind (0/1), trajectory (0/1), hearing (0/1/2), touch (0/1/2)
verdict  0 undecided, 1 same individual, 2 different, 3 conflict
         (different kind but same individual)
```

Decisive channels come first: hearing or touch saying "different" wins; saying
"same" wins over trajectory; trajectory is the fallback; appearance alone never
decides identity.

```text
V1 DECIDE 1,3,2,2
         same       conflict   hearing-no  trajectory-no
```

## Verification

```text
make BOARD=virt all && make BOARD=rpi3 all
bash tests/run_qemu.sh
purity: ok (assembly, static, no C runtime)
```

# V1.2.0 — identity as a graph, references, exploration, method preconditions

Four items from SparkAgent V3.8 that were previously listed as "needs dynamic
memory" are now in the kernel as fixed tables (16 nodes, 16 merges, 16
references, 16 positions). When a table fills, the call returns 0 and the caller
decides what to do.

## `kernel/spark/graph.S`

```text
uf_*        union-find over un-negated merges (subject components)
merge_*     merge claims: add, negate with a reason, find, rebuild components
ref_*       references: add (subject, version), latest version, stale check
explore_*   no-goal exploration: return the next place not yet visited
```

Boot output:

```text
V1 MERGE comps=3 after_neg=4 REF latest=2 stale=1 EXPLORE next=0,1,2
```

## `judge.S: propose_methods` replaced

The old version ranked methods by similarity only. The new one applies the V3.8
precondition first: a method is available only if the record bits it needs are
present (`method_set_needs`), then similarity ranks what is left.

```text
V1 METHODS avail=2/3        three methods, two with precondition satisfied
```

## Verification

```text
make BOARD=virt all && make BOARD=rpi3 all
bash tests/run_qemu.sh
purity: ok (assembly, static, no C runtime)
```

# V1.1.0 — same kind, same individual, and one value rule

Two modules from SparkAgent V3.8 were ported into the kernel. Both are small and
keep the same constraints: assembly only, static, no C runtime, loadable
sections limited to `.text`, `.rodata`, `.bss`.

## `kernel/spark/value.S`

```text
every action records one result: closing a gap +2, a contradiction -1
choice: keep the action that just closed a gap;
        drop the one that just contradicted;
        try an untried one; otherwise take a recent +2
no accumulation decides anything (a sum is kept only for display)
```

Boot output:

```text
V1 VALUE score=5 pick=1 first=1
```

## `kernel/spark/identity.S`

```text
same_kind        appearance bytes equal        "is it the same kind of thing"
same_individual  direction-change sequence     "is it the same one"
conflict         different kind, same individual
```

Boot output:

```text
V1 IDENT KEQ=1 KNE=0 IEQ=1 INE=0 CONFLICT=1
```

## Verification

```text
make BOARD=virt all && make BOARD=rpi3 all
bash tests/run_qemu.sh
purity: ok (assembly, static, no C runtime)
```

Both boards print the new lines; the purity gate still passes.

# SparkOS V2.0.0

First clean version. Everything that did not survive experiments is gone.

## Removed

```text
spark.S    object model (an_add / an_observe / UQ)
whole.S    S3 whole binding
sensor.S   S4 sensor/actuator rings and safety envelope
unified.S  S4 unified scheduling loop
```

The UQ queue, the whole-binding layer, the sensor rings and the scheduler
were all superseded by the judgment layer, the C/W groups and the generic
sensor interface.

## Kept

```text
judge.S    byte-exact comparison, indexes, gaps, gaps close, record zone
v311.S     reversible negation with reasons, C/W groups, direction domain,
           problem counters, candidate-set prediction
vars.S     single-linkage clustering, largest-gap cut, variables,
           P1/P2 ledger, problem-driven selection
probe.S    motion from signed frame difference; tests that send commands
           through the actuator table and read through the sensor table
sensors.S  generic sensor/actuator tables with null, pattern, uart, track
main.S     sensor loop, actuator demo, then wfi
```

## Boot output

```text
SparkOS V2
V1 JUDGE A=1 N=2 GAP=2 CLOSED=1
S4-X REAFF=1 CYCLE=1 C=1 W=1 D=45,30 PRED=1/1 P1=1 P2=0
V1 LOOP ticks=8 reads=8 units=8 gaps=2 ACT=2
V1 VAR cluster=6 box=96,120 P2=4 P=1011 SPOR=1 EXP=1
V1 done
```

## Limits

Never run on physical hardware. No drivers. The properties printed by the
variable line describe the pattern driver, not a world.
