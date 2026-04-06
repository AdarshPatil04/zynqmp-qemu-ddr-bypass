#!/bin/bash
#
# Manual NOR Boot Script (Terminal-based execution)
# Run all steps in sequence from a single script
#

set -e

# ── Configuration ──────────────────────────────────────────────────
WD=/home/adarshpatil04/workspace/qemu-run
BOOT=/home/adarshpatil04/workspace/boot
MYQEMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64
MYPMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel

APU_DTB=$WD/zynqmp-qemu-multiarch-arm-custom.dtb
PMU_DTB=$WD/zynqmp-qemu-multiarch-pmu.dtb
PMU_ROM=$WD/pmu_rom_qemu_sha3.elf
PMUFW=$BOOT/zynqmp_pmufw.elf
FSBL=$BOOT/fsbl.elf
BOOT_BIN=$BOOT/BOOT.BIN
FLASH_LO=$WD/flash_parallel_lo.bin
FLASH_HI=$WD/flash_parallel_hi.bin
FLASH_CHIP_SIZE_MB=64

BACKEND_LOG=$WD/qemu_backend_debug.log
HOOKS_LOG=$WD/hooks.log
UART_LOG=$WD/uart0.log

WAIT_GDB=false
BOOT_MODE=1

# ── Functions ──────────────────────────────────────────────────────
regenerate_parallel_flash_images() {
    local chip_size_bytes=$((FLASH_CHIP_SIZE_MB * 1024 * 1024))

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

# ── Cleanup & graceful shutdown ────────────────────────────────────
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
        echo "[LAUNCH] Sending SIGTERM to APU (PID=$APU_PID)..."
        kill -TERM "$APU_PID" 2>/dev/null
        wait "$APU_PID" 2>/dev/null || true
    fi
    
    if [ -n "$PMU_PID" ] && kill -0 "$PMU_PID" 2>/dev/null; then
        echo "[LAUNCH] Sending SIGTERM to PMU (PID=$PMU_PID)..."
        kill -TERM "$PMU_PID" 2>/dev/null
        wait "$PMU_PID" 2>/dev/null || true
    fi
    
    echo "[LAUNCH] All QEMU processes stopped."
    echo "[LAUNCH] Log files saved:"
    if [ -f "$BACKEND_LOG" ]; then
        echo "  $(wc -l < "$BACKEND_LOG") lines in $BACKEND_LOG"
    fi
    if [ -f "$HOOKS_LOG" ]; then
        echo "  $(wc -l < "$HOOKS_LOG") lines in $HOOKS_LOG"
    fi
    if [ -f "$UART_LOG" ]; then
        echo "  $(wc -l < "$UART_LOG") lines in $UART_LOG"
    fi

    trap - SIGINT SIGTERM SIGQUIT SIGHUP
    exit 0
}

trap cleanup SIGINT SIGTERM SIGQUIT SIGHUP

# ── Main execution ────────────────────────────────────────────────
echo "[LAUNCH] Manual NOR Boot Script"
echo ""

# Step 1: Cleanup
echo "[LAUNCH] Step 1: Cleaning up previous session..."
pkill -f "qemu-system-(aarch64|microblazeel)" 2>/dev/null || true
sleep 1

rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /dev/shm/qemu_ddr
truncate -s 4G /dev/shm/qemu_ddr

> "$BACKEND_LOG"
> "$HOOKS_LOG"
> "$UART_LOG"

echo "[LAUNCH] Shared memory and logs cleared."

# Step 2: BOOT.BIN splitting
echo "[LAUNCH] Step 2: Splitting BOOT.BIN into parallel flash lanes..."
if [ ! -f "$BOOT_BIN" ]; then
    echo "[ERROR] BOOT.BIN not found: $BOOT_BIN"
    exit 1
fi

regenerate_parallel_flash_images
echo "[LAUNCH] Lane files generated."

# Step 3: Start PMU
echo "[LAUNCH] Step 3: Starting PMU (MicroBlaze)..."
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
echo "[LAUNCH] Waiting for PMU to stabilize..."

# Step 4: Start APU
echo "[LAUNCH] Step 4: Starting APU (AArch64) with boot mode=$BOOT_MODE..."

$MYQEMU \
    -M arm-generic-fdt \
    -monitor none \
    -chardev "file,id=serial0,path=$UART_LOG" \
    -serial chardev:serial0 \
    -serial /dev/null \
    -display none -nographic \
    -audio none \
    -global xlnx,zynqmp-boot.cpu-num=0 \
    -global xlnx,zynqmp-boot.use-pmufw=true \
    -global xlnx,zynqmp-boot.load-pmufw-cfg=false \
    -hw-dtb "$APU_DTB" \
    -device "loader,file=$FSBL,cpu-num=0" \
    -drive "file=$FLASH_LO,if=mtd,format=raw,index=0" \
    -drive "file=$FLASH_HI,if=mtd,format=raw,index=1" \
    -boot "mode=$BOOT_MODE" \
    -mem-path /dev/shm/qemu_ddr -m 4G \
    -machine-path /tmp/qemu-shm \
    -s \
    -S \
    >> "$BACKEND_LOG" 2>&1 &

APU_PID=$!
echo "[LAUNCH] APU started (PID=$APU_PID)"
echo ""
echo "[LAUNCH] Both PMU and APU are running."
echo "[LAUNCH] Monitor logs in another terminal:"
echo "  tail -f $UART_LOG"
echo "  tail -f $BACKEND_LOG"
echo "  tail -f $HOOKS_LOG"
echo ""
echo "[LAUNCH] Press Ctrl+C in this terminal to stop both processes gracefully."
echo ""

# Wait forever (cleanup trap will handle Ctrl+C)
wait
