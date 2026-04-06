# NOR Raw Commands - CHOOSE YOUR APPROACH

## ✅ RECOMMENDED: Use the Executable Script

The easiest way to run NOR boot with proper cleanup is to use the provided bash script:

```bash
cd /home/adarshpatil04/workspace/qemu-run
./nor_boot_manual.sh
```

**What it does automatically:**
1. Cleans up shared memory and logs
2. Splits BOOT.BIN into parallel flash lanes (even/odd bytes)
3. Defines graceful cleanup function with trap handlers
4. Starts PMU (MicroBlaze) in background
5. Starts APU (AArch64) with boot mode=1
6. Sets up signal handler for Ctrl+C
7. Waits for completion (gracefully shuts down on Ctrl+C)

**To customize boot mode:**
Edit the script line: `BOOT_MODE=1` and change to `BOOT_MODE=2` for QSPI 32-bit mode.

---

## Alternative: Manual Terminal Execution (Non-Interactive)

If you prefer to copy-paste commands manually, use this order:

### Terminal 1 (cleanup + PMU)

**Step 1: Cleanup shared memory and logs**
```bash
rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /dev/shm/qemu_ddr
truncate -s 4G /dev/shm/qemu_ddr

> /home/adarshpatil04/workspace/qemu-run/qemu_backend_debug.log
> /home/adarshaptil04/workspace/qemu-run/hooks.log
> /home/adarshaptil04/workspace/qemu-run/uart0.log
```

**Step 2: Split BOOT.BIN into parallel flash lanes**
```bash
python3 - /home/adarshpatil04/workspace/boot/BOOT.BIN \
  /home/adarshpatil04/workspace/qemu-run/flash_parallel_lo.bin \
  /home/adarshpatil04/workspace/qemu-run/flash_parallel_hi.bin \
  67108864 <<'PY'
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
print(f"Generated {lo_path.name} and {hi_path.name}")
PY
```

**Step 3: Start PMU (background)**
```bash
/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel \
    -M microblaze-fdt \
    -serial /dev/null -serial /dev/null \
    -display none -nographic \
    -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-pmu.dtb \
    -kernel /home/adarshaptil04/workspace/qemu-run/pmu_rom_qemu_sha3.elf \
    -device loader,file=/home/adarshpatil04/workspace/boot/zynqmp_pmufw.elf \
    -device loader,addr=0xfd1a0074,data=0x01011003,data-len=4 \
    -device loader,addr=0xfd1a007c,data=0x01010f03,data-len=4 \
    -mem-path /dev/shm/qemu_ddr -m 4G \
    -machine-path /tmp/qemu-shm \
    >> /home/adarshpatil04/workspace/qemu-run/qemu_backend_debug.log 2>&1 &

PMU_PID=$!
echo "PMU started with PID=$PMU_PID"
sleep 3
```

### Terminal 2 (APU - wait 3 seconds after Terminal 1 Step 3)

**Choose ONE:**

**Option A: APU boot mode 1 (QSPI 24-bit)**
```bash
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
    -M arm-generic-fdt \
    -monitor none \
    -chardev file,id=serial0,path=/home/adarshaptil04/workspace/qemu-run/uart0.log \
    -serial chardev:serial0 \
    -serial /dev/null \
    -display none -nographic \
    -audio none \
    -global xlnx,zynqmp-boot.cpu-num=0 \
    -global xlnx,zynqmp-boot.use-pmufw=true \
    -global xlnx,zynqmp-boot.load-pmufw-cfg=false \
    -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
    -device loader,file=/home/adarshpatil04/workspace/boot/fsbl.elf,cpu-num=0 \
    -drive file=/home/adarshpatil04/workspace/qemu-run/flash_parallel_lo.bin,if=mtd,format=raw,index=0 \
    -drive file=/home/adarshaptil04/workspace/qemu-run/flash_parallel_hi.bin,if=mtd,format=raw,index=1 \
    -boot mode=1 \
    -mem-path /dev/shm/qemu_ddr -m 4G \
    -machine-path /tmp/qemu-shm \
    -s \
    -S \
    >> /home/adarshpatil04/workspace/qemu-run/qemu_backend_debug.log 2>&1 &
```

**Option B: APU boot mode 2 (QSPI 32-bit)**
```bash
/home/adarshaptil04/workspace/qemu/build/qemu-system-aarch64 \
    -M arm-generic-fdt \
    -monitor none \
    -chardev file,id=serial0,path=/home/adarshaptil04/workspace/qemu-run/uart0.log \
    -serial chardev:serial0 \
    -serial /dev/null \
    -display none -nographic \
    -audio none \
    -global xlnx,zynqmp-boot.cpu-num=0 \
    -global xlnx,zynqmp-boot.use-pmufw=true \
    -global xlnx,zynqmp-boot.load-pmufw-cfg=false \
    -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
    -device loader,file=/home/adarshaptil04/workspace/boot/fsbl.elf,cpu-num=0 \
    -drive file=/home/adarshaptil04/workspace/qemu-run/flash_parallel_lo.bin,if=mtd,format=raw,index=0 \
    -drive file=/home/adarshaptil04/workspace/qemu-run/flash_parallel_hi.bin,if=mtd,format=raw,index=1 \
    -boot mode=2 \
    -mem-path /dev/shm/qemu_ddr -m 4G \
    -machine-path /tmp/qemu-shm \
    -s \
    -S \
    >> /home/adarshaptil04/workspace/qemu-run/qemu_backend_debug.log 2>&1 &
```

### Terminal 3 (Watch logs)

```bash
tail -f /home/adarshaptil04/workspace/qemu-run/uart0.log \
       /home/adarshaptil04/workspace/qemu-run/qemu_backend_debug.log \
       /home/adarshaptil04/workspace/qemu-run/hooks.log
```

---

## Cleanup Function (For Manual Approach)

If running manually, define this in Terminal 1 **before starting PMU**:

```bash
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
    if [ -n "$APU_PID" ] && kill -0 "$APU_PID" 2>/dev/null; then
        kill -TERM "$APU_PID" 2>/dev/null
        wait "$APU_PID" 2>/dev/null || true
    fi
    if [ -n "$PMU_PID" ] && kill -0 "$PMU_PID" 2>/dev/null; then
        kill -TERM "$PMU_PID" 2>/dev/null
        wait "$PMU_PID" 2>/dev/null || true
    fi
    echo "[LAUNCH] All QEMU processes stopped."
    trap - SIGINT SIGTERM SIGQUIT SIGHUP
    exit 0
}

trap cleanup SIGINT SIGTERM SIGQUIT SIGHUP
```

---

## Success Markers

**UART (uart0.log):**
```
Image Header Table Offset 0x8C0
All Partitions Loaded
Exit from FSBL
Hello World
```

**Backend Debug (qemu_backend_debug.log):**
```
[PLL-BYPASS] Mapped ...
[PLL-BYPASS] Mapped ...
```

---

## Graceful Exit

**Using the script (recommended):**
```bash
Ctrl+C    # Script will gracefully shutdown both processes
```

**Manual execution:**
```bash
# After defining cleanup function, Ctrl+C in Terminal 1 will trigger:
Ctrl+C    # Sends SIGTERM to APU and PMU, waits for clean exit
```
