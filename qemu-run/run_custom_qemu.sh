#!/bin/bash
#
# Unified NOR Flash Boot Script for Custom QEMU (ZynqMP ZCU102)
#
# Features:
#   1. PLL bypass via memory-mapped peripheral (no GDB hacks needed)
#   2. NOR flash boot mode (mode=1)
#   3. File-based logging (no stderr, append-only)
#   4. Graceful shutdown via SIGTERM/SIGINT (fclose, proper cleanup)
#   5. GDB server available on :1234 for frontend debugging
#
# Usage:
#   ./run_custom_qemu.sh          # Normal run (waits for GDB or runs)
#   ./run_custom_qemu.sh --no-gdb # Run without waiting for GDB
#

set -e

# ── Paths ────────────────────────────────────────────────────────────
WD=/home/adarshpatil04/workspace/qemu-run
BOOT=/home/adarshpatil04/workspace/boot
MYQEMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64
MYPMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel
GDB=/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb

APU_DTB=$WD/zynqmp-qemu-multiarch-arm-custom.dtb
PMU_DTB=$WD/zynqmp-qemu-multiarch-pmu.dtb
PMU_ROM=$WD/pmu_rom_qemu_sha3.elf
PMUFW=$BOOT/zynqmp_pmufw.elf
FSBL=$BOOT/fsbl.elf
BOOT_BIN=$BOOT/BOOT.BIN
FLASH_LO=$WD/flash_parallel_lo.bin
FLASH_HI=$WD/flash_parallel_hi.bin
FLASH_CHIP_SIZE_MB=64
SD_IMG=$WD/qemu_sd.img

BACKEND_LOG=$WD/qemu_backend_debug.log
HOOKS_LOG=$WD/hooks.log
UART_LOG=$WD/uart0.log

# ── Parse args ───────────────────────────────────────────────────────
WAIT_GDB=true
BOOT_MODE=1
BOOT_DEVICE="nor"

usage() {
    cat <<EOF
Usage:
  ./run_custom_qemu.sh [--no-gdb] [--boot-mode <num>] [--nor|--sd]

Options:
  --no-gdb           Run without freezing CPU for GDB
  --boot-mode <num>  QEMU boot mode number (default: 1)
  --nor              Use NOR flash image (dual-parallel QSPI, if=mtd)
  --sd               Use SD image (qemu_sd.img, if=sd,index=1)
EOF
}

regenerate_parallel_flash_images() {
    local chip_size_bytes=$((FLASH_CHIP_SIZE_MB * 1024 * 1024))

    if ! command -v python3 >/dev/null 2>&1; then
        echo "[ERROR] python3 is required to generate NOR flash lane images"
        exit 1
    fi

    python3 - "$BOOT_BIN" "$FLASH_LO" "$FLASH_HI" "$chip_size_bytes" <<'PY'
import pathlib
import sys

boot_path = pathlib.Path(sys.argv[1])
lo_path = pathlib.Path(sys.argv[2])
hi_path = pathlib.Path(sys.argv[3])
chip_size = int(sys.argv[4])

boot = boot_path.read_bytes()
lo = bytearray([0xFF]) * chip_size
hi = bytearray([0xFF]) * chip_size

for i, b in enumerate(boot):
    idx = i // 2
    if idx >= chip_size:
        break
    if i & 1:
        hi[idx] = b
    else:
        lo[idx] = b

lo_path.write_bytes(lo)
hi_path.write_bytes(hi)
print(f"Generated {lo_path.name} and {hi_path.name} from {boot_path.name}")
PY
}

for arg in "$@"; do
    case "$arg" in
        --no-gdb) WAIT_GDB=false ;;
        --nor) BOOT_DEVICE="nor" ;;
        --sd) BOOT_DEVICE="sd" ;;
        --help|-h)
            usage
            exit 0
            ;;
    esac
done

while [ "$#" -gt 0 ]; do
    case "$1" in
        --boot-mode)
            shift
            if [ -z "$1" ]; then
                echo "[ERROR] --boot-mode requires a numeric value"
                exit 1
            fi
            BOOT_MODE="$1"
            ;;
    esac
    shift
done

if ! [[ "$BOOT_MODE" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] Invalid --boot-mode '$BOOT_MODE' (must be numeric)"
    exit 1
fi

if [ "$BOOT_DEVICE" = "sd" ]; then
    if [ ! -f "$SD_IMG" ]; then
        echo "[ERROR] SD image not found: $SD_IMG"
        exit 1
    fi
    USE_SD=true
else
    if [ ! -f "$BOOT_BIN" ]; then
        echo "[ERROR] BOOT.BIN not found: $BOOT_BIN"
        exit 1
    fi

    if [ ! -f "$FLASH_LO" ] || [ ! -f "$FLASH_HI" ] ||
       [ "$BOOT_BIN" -nt "$FLASH_LO" ] || [ "$BOOT_BIN" -nt "$FLASH_HI" ]; then
        echo "[LAUNCH] Preparing dual-parallel NOR images from $BOOT_BIN ..."
        regenerate_parallel_flash_images
    fi

    USE_SD=false
fi

# ── Cleanup previous runs ───────────────────────────────────────────
echo "[LAUNCH] Cleaning up previous QEMU instances..."
pkill -f "qemu-system-(aarch64|microblazeel)" 2>/dev/null || true
sleep 1

# Shared memory for multiarch
rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /dev/shm/qemu_ddr
truncate -s 4G /dev/shm/qemu_ddr

# Clear log files (new session)
> "$BACKEND_LOG"
> "$HOOKS_LOG"
> "$UART_LOG"

echo "[LAUNCH] Logs:"
echo "  Backend : $BACKEND_LOG"
echo "  Hooks   : $HOOKS_LOG"
echo "  UART    : $UART_LOG"

# ── Trap for graceful shutdown ───────────────────────────────────────
PMU_PID=""
APU_PID=""
CLEANUP_DONE=0

cleanup() {
    if [ "$CLEANUP_DONE" -eq 1 ]; then
        return
    fi
    CLEANUP_DONE=1

    echo ""
    echo "[LAUNCH] Graceful shutdown..."
    # Send SIGTERM (not SIGKILL) so QEMU's signal handlers can fclose logs
    if [ -n "$APU_PID" ] && kill -0 "$APU_PID" 2>/dev/null; then
        kill -TERM "$APU_PID" 2>/dev/null
        wait "$APU_PID" 2>/dev/null || true
    fi
    if [ -n "$PMU_PID" ] && kill -0 "$PMU_PID" 2>/dev/null; then
        kill -TERM "$PMU_PID" 2>/dev/null
        wait "$PMU_PID" 2>/dev/null || true
    fi
    echo "[LAUNCH] All QEMU processes stopped."
    echo "[LAUNCH] Log files saved:"
    echo "  $(wc -l < "$BACKEND_LOG") lines in $BACKEND_LOG"
    echo "  $(wc -l < "$HOOKS_LOG") lines in $HOOKS_LOG"
    echo "  $(wc -l < "$UART_LOG") lines in $UART_LOG"

    trap - SIGINT SIGTERM SIGQUIT SIGHUP
    exit 0
}

trap cleanup SIGINT SIGTERM SIGQUIT SIGHUP

# ── Launch PMU (MicroBlaze) ──────────────────────────────────────────
echo "[LAUNCH] Starting PMU emulator..."
$MYPMU \
    -M microblaze-fdt \
    -serial /dev/null -serial /dev/null \
    -display none -nographic \
    -hw-dtb "$PMU_DTB" \
    -kernel "$PMU_ROM" \
    -device loader,file="$PMUFW" \
    -device loader,addr=0xfd1a0074,data=0x01011003,data-len=4 \
    -device loader,addr=0xfd1a007c,data=0x01010f03,data-len=4 \
    -mem-path /dev/shm/qemu_ddr -m 4G \
    -machine-path /tmp/qemu-shm \
    >> "$BACKEND_LOG" 2>&1 &

PMU_PID=$!
echo "[LAUNCH] PMU started (PID=$PMU_PID)"
sleep 3

# ── Launch APU (AArch64) - NOR Flash Boot Mode ──────────────────────
echo "[LAUNCH] Starting APU emulator ($BOOT_DEVICE boot mode=$BOOT_MODE)..."

# Build APU command
APU_ARGS=(
    -M arm-generic-fdt
    -monitor none
    -chardev "file,id=serial0,path=$UART_LOG"
    -serial chardev:serial0
    -serial /dev/null
    -display none -nographic
    -audio none
    -global xlnx,zynqmp-boot.cpu-num=0
    -global xlnx,zynqmp-boot.use-pmufw=true
    -global xlnx,zynqmp-boot.load-pmufw-cfg=false
    -hw-dtb "$APU_DTB"
    -device "loader,file=$FSBL,cpu-num=0"
)

# Add selected boot media and mode
if [ "$USE_SD" = true ]; then
    APU_ARGS+=( -sd "$SD_IMG" )
else
    APU_ARGS+=( -drive "file=$FLASH_LO,if=mtd,format=raw,index=0" )
    APU_ARGS+=( -drive "file=$FLASH_HI,if=mtd,format=raw,index=1" )
fi

APU_ARGS+=(
    -boot "mode=$BOOT_MODE"
    -mem-path /dev/shm/qemu_ddr -m 4G
    -machine-path /tmp/qemu-shm
    -s
)

if [ "$WAIT_GDB" = true ]; then
    # -S = freeze CPU at startup, wait for GDB 'continue'
    APU_ARGS+=(-S)
    echo "[LAUNCH] GDB server on :1234 (CPU frozen, waiting for 'continue')"
fi

$MYQEMU "${APU_ARGS[@]}" >> "$BACKEND_LOG" 2>&1 &
APU_PID=$!
echo "[LAUNCH] APU started (PID=$APU_PID)"
sleep 2

# ── GDB frontend (optional) ─────────────────────────────────────────
if [ "$WAIT_GDB" = true ] && [ -x "$GDB" ]; then
    echo "[LAUNCH] Connecting GDB to verify FSBL boot..."
    $GDB -batch \
        -ex "set remotetimeout 60" \
        -ex "target remote :1234" \
        -ex "b XFsbl_Exit" \
        -ex "continue" \
        -ex "info reg pc" \
        -ex "detach" \
        "$FSBL" >> "$BACKEND_LOG" 2>&1
    echo "[LAUNCH] GDB session complete."
fi

# ── Wait and show output ────────────────────────────────────────────
echo ""
echo "============================================"
echo "  QEMU running. Press Ctrl+C to stop."
echo "============================================"
echo ""
echo "=== UART Output (tail -f $UART_LOG) ==="
tail -f "$UART_LOG" &
TAIL_PID=$!

# Wait for APU to exit
wait "$APU_PID" 2>/dev/null || true

# Cleanup tail
kill "$TAIL_PID" 2>/dev/null || true

cleanup
