# SparkOS V2 Status

- Version: **V1.0.0**
- Targets: QEMU `virt` (cortex-a57), Raspberry Pi 3B under QEMU `raspi3b`
- Source: pure AArch64 assembly, 4 files
- Runtime: bare metal, no libc, no C runtime, no scheduler

## What is in V1

```text
boot      entry, EL drop, UART, exception vectors, timer, allocator
judge     Ard byte comparison, indexes, gaps, record zone
v311      reversible negation, C groups/wholes, direction, problems, prediction
main      boot script, sensor loop, actuator demo, then wfi
sensors   generic sensor/actuator tables with null/pattern/uart/track drivers
vars      full single-linkage clustering, variables, problem ledger, selection
probe     motion from signed frame difference; tests drive actuator + read sensor
```

## Removed from earlier versions

```text
object model (an_add/an_observe)    moved out of the boot path
UQ queue                            no longer part of the design
whole binding (S3)                  superseded
sensor/actuator rings (S4)          no hardware to drive them
behaviour scheduler (S2)            no behaviours to schedule
```

## Verified locally

```text
dual-board boot      both profiles boot and print the expected lines
purity gate          assembly only, static, no C runtime
judge line           V1 JUDGE A=1 N=2 GAP=2 CLOSED=1
v311 line            S4-X REAFF=1 CYCLE=1 C=1 W=1 D=45,30 PRED=1/1 P1=1 P2=0
sensor loop          V1 LOOP ticks=8 reads=8 units=8 gaps=2 ACT=2
variable line        V1 VAR cluster=6 box=96,120 P2=4 P=1011 SPOR=1 EXP=1
```

## Not verified

```text
never run on physical hardware
no drivers (CSI, I2S, I2C, USB)
no storage
```
