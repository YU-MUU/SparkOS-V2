# SparkOS V2 Manifest

## Source

```text
kernel/arch/arm64/boot.S      entry, EL drop, UART, vectors, timer, allocator
kernel/spark/judge.S          byte comparison, indexes, gaps, record zone
kernel/spark/v311.S           reversible negation, C/W, direction, prediction
kernel/spark/sensors.S        sensor and actuator tables + drivers
kernel/spark/vars.S           clustering, variables, problem ledger
kernel/spark/probe.S          motion probe, test execution
kernel/spark/main.S           boot script
kernel/board/virt/            QEMU virt constants and linker script
kernel/board/rpi3/            Raspberry Pi 3B constants and linker script
kernel/board/rpi3/config.txt  firmware config template
tests/run_qemu.sh             dual-board boot test
tests/check_pure.sh           purity gate
tools/prepare_sdcard.sh       SD-card payload builder
boot/                         Pi 3B firmware files (start.elf, bootcode.bin, ...)
docs/BRINGUP.zh.md            flashing and bring-up steps (untested)
```

## Build

```text
make BOARD=virt all
make BOARD=rpi3 all
make test
```

## Not included

```text
no C sources, no headers, no C runtime
no hardware drivers (CSI, I2S, I2C, USB)
no storage layer
```
