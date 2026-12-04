#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! qemu-system-aarch64 -M help | grep -q '^raspi3b '; then
  echo "QEMU does not provide the raspi3b machine (needs qemu-system-arm >= 2.12)" >&2
  exit 1
fi

COMMON=(
  "SparkOS V2"
  "V2 JUDGE A=1 N=2 GAP=2 CLOSED=1"
  "S4-X REAFF=1 CYCLE=1 C=1 W=1 D=45,30 PRED=1/1 P1=1 P2=0"
  "V2 LOOP ticks=8 reads=8 units=8 gaps=2 ACT=2"
  "V2 VAR cluster=6 box=96,120 P2=4 P=1011 SPOR=1 EXP=1"
  "V2 VALUE score=5 pick=1 first=1"
  "V2 IDENT KEQ=1 KNE=0 IEQ=1 INE=0 CONFLICT=1"
  "V2 MERGE comps=3 after_neg=4 REF latest=2 stale=1 EXPLORE next=0,1,2"
  "V2 METHODS avail=2/3"
  "V2 CONFLICT hit=1 comps=4"
  "V2 DECIDE 1,3,2,2"
  "V2 done"
)

check_board() {
  local board="$1" tag="$2" machine log s
  case "$board" in
    virt) machine="-M virt -cpu cortex-a57 -m 256" ;;
    rpi3) machine="-M raspi3b -m 1024" ;;
    *) echo "unknown board: $board"; exit 1 ;;
  esac
  log="build/$board/serial.log"
  echo "== $board"
  # shellcheck disable=SC2086
  # -nic none：CI 上的 qemu 找不到 efi-virtio.rom，默认网卡会直接失败
  timeout 8 qemu-system-aarch64 $machine -nographic -nic none \
      -kernel "build/$board/sparkos.elf" > "$log" 2>&1 || true
  for s in "SparkOS V2 [$tag]" "${COMMON[@]}"; do
    if ! grep -qF "$s" "$log"; then
      echo "missing on $board: $s"
      cat "$log"
      exit 1
    fi
  done
  cat "$log"
}

make BOARD=virt all >/dev/null
make BOARD=rpi3 all >/dev/null
check_board virt virt
check_board rpi3 rpi3
bash tests/check_pure.sh
