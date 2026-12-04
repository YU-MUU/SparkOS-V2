# SparkOS V2

A bare-metal AArch64 kernel in assembly, reduced to the parts that survived
experiments: byte-exact judgment, gaps, reversible negation, one value rule
(+2 / -1), and identity as a graph of merge claims. One linear boot script,
then `wfi`.

Version V2.0.0. The paper (`paper_v2.pdf`) is *SparkOS V2: One Operation on
Bare Metal*.

Repository: <https://github.com/YU-MUU/SparkOS-V2>

**Software** [![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24817878.svg)](https://doi.org/10.5281/zenodo.24817878)
**Paper** [![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24818009.svg)](https://doi.org/10.5281/zenodo.24818009)

V2 adds the modules ported from SparkAgent V3.8: `value.S` (the +2/−1 rule and
action selection), `identity.S` (same kind versus same individual, cross-channel
decision), and `graph.S` (merge claims, union-find, versioned references,
no-goal exploration, conflict detection).

## Paper

*SparkOS V2: One Operation on Bare Metal* —
<https://doi.org/10.5281/zenodo.24818009>.

> **Hardware-ready, not hardware-verified.** The image builds for the
> Raspberry Pi 3B and the SD-card builder is included, but this code has
> never run on a physical board. Read `docs/BRINGUP.zh.md` before flashing.

## What it does

```text
compare bytes         two units are the same iff their bytes are identical
same kind             appearance equal: is it the same kind of thing
same individual       direction-change sequence equal: is it the same one
value rule            closing a gap +2, opening a contradiction -1, no sums
match                 add an index; move nothing
failure               record a gap ("data insufficient here")
negate                a claim with reasons; the reason stays on the A side
re-affirm             when every reason is defeated, the claim returns to A
                      when reasons defeat each other, record "cycle" and stop
```

The boot output is the whole demonstration:

```text
SparkOS V2
V2 JUDGE A=1 N=2 GAP=2 CLOSED=1
S4-X REAFF=1 CYCLE=1 C=1 W=1 D=45,30 PRED=1/1 P1=1 P2=0
V2 VALUE score=5 pick=1 first=1
V2 IDENT KEQ=1 KNE=0 IEQ=1 INE=0 CONFLICT=1
V2 DECIDE 1,3,2,2
V2 MERGE comps=3 after_neg=4 REF latest=2 stale=1 EXPLORE next=0,1,2
V2 CONFLICT hit=1 comps=4
V2 METHODS avail=2/3
V2 done
```

## Variables and the problem ledger

Ported without simplification, in `kernel/spark/vars.S`:

```text
points        s16 centimetres, capacity 16
distances     pairwise Euclidean, integer square root
clustering    single linkage: merge by increasing distance, cut at the
              largest ratio between consecutive merge distances
variable      bounding box of the largest cluster + four tri-state properties
problems      P1 unexplained motion, P2 undetermined property
selection     P2 first (go test), then P1 (go look), else explore
```

The boot line:

```text
V2 VAR cluster=6 box=96,120 P2=4 P=1011 SPOR=1 EXP=1
```

One row of six points and one outlier pair produces a cluster of six; the
variable opens four undetermined properties, each becomes a P2, each is
closed by a test, then the single P1 is closed as sporadic after a visit,
then the system explores once.

The tests are performed, not just recorded: `test_prop` sends commands through
the actuator table and reads through the sensor table, then derives motion
from the bytes that came back (signed frame difference). On the pattern
driver the properties come out as `1011`; with a camera and a motor attached
the same code pokes the real world.

## Sensor and actuator interfaces

Two tables, both in `kernel/spark/sensors.S`. A driver is three words:
name, init, read (or write).

```text
sensor_tab     name · init · read
               read(x0=buf, w1=cap) -> w0=bytes written (0 = nothing this tick)

actuator_tab   name · init · write
               write(w0=command) -> no return
```

Built in: `null` (nothing), `pattern` (a test pattern, 12 bytes per tick),
`uart` (reads a byte, currently discarded), `track` (records the last
command; a stub for a real motor driver).

The boot loop calls every sensor once per tick, feeds whatever came back
into the judgment layer, and counts gaps. Output:

```text
V2 LOOP ticks=8 reads=8 units=8 gaps=2 ACT=2
```

**Adding hardware means adding one row to a table and writing two
functions. Nothing else in the kernel changes.**

### Writing a CSI camera adapter

```text
read(x0=buf, w1=cap):
    if no frame ready: return 0
    capture one 16x12 grey frame into a local buffer
    call encode_units (already in judge.S) to turn it into 12-byte units
    copy the units into buf if cap allows
    return bytes written
```

The interface expects *already encoded units*, not raw pixels. Encoding
lives in the kernel so every camera gives the same bytes; that is the whole
point of the design.

### Writing a track adapter

```text
write(w0=command):
    split command into left/right PWM (differential drive)
    write the two channels to your motor controller
```

A signed command is the only contract: positive forward, negative reverse,
zero stop. How it is split is the adapter's business.

### Limits

```text
four sensors, four actuators
read() must not block: no data this tick means return 0
no interrupts: sensors are polled once per tick
```

## Layout

```text
kernel/arch/arm64/boot.S   entry, EL drop, UART, vectors, timer, allocator
kernel/spark/judge.S       byte comparison, indexes, gaps, record zone
kernel/spark/v311.S        reversible negation, C/W, direction, problems
kernel/spark/main.S        the boot script
kernel/spark/sensors.S     sensor/actuator tables, pattern driver
kernel/spark/vars.S        variables, problem ledger, method selection
kernel/spark/probe.S       property tests as actuator-sensor actions
kernel/spark/value.S       the +2/-1 rule
kernel/spark/identity.S    same kind, same individual, cross-channel decision
kernel/spark/graph.S       merge claims, union-find, refs, exploration
kernel/board/{virt,rpi3}/  board constants and linker scripts
tests/                     dual-board boot test, purity gate
tools/                     SD-card payload builder
boot/                      firmware files for the Pi 3B
```

Ten assembly files, about 4,000 lines.

## Build

```bash
make BOARD=virt all      # QEMU virt
make BOARD=rpi3 all      # Raspberry Pi 3B
make test                # boot both profiles, assert the lines above
```

## Make an SD card image

```bash
make BOARD=rpi3 all
./tools/prepare_sdcard.sh          # writes build/rpi3/sdcard.img
```

The image embeds `boot/`, so it can be written without network access.
**It has not been booted on a real Pi.**

## What is not here

```text
no hardware validation
no drivers: CSI, I2S, I2C, USB
no scheduler, no sensor rings, no object model
no storage
```

## License

AGPL-3.0-or-later. See `LICENSE`.
