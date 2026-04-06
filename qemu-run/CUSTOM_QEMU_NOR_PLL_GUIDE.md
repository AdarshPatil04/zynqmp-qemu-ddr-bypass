# Custom QEMU ZynqMP NOR Boot + PLL Bypass Guide

Date: 31 March 2026

## 1) Goal Summary

This setup achieves all required goals on custom QEMU:

1. PLL and DDR wait-loop bypass is done using MMIO peripheral behavior (no instruction patching).
2. PLL-related status reads return ready/locked values expected by FSBL.
3. NOR flash boot works in both boot mode 1 (QSPI 24-bit) and boot mode 2 (QSPI 32-bit).
4. Logging is file-based (append mode), not stderr-dependent.
5. Graceful close is signal-based and log files are closed with fflush/fclose.

## 2) What Was Actually Stuck Earlier

The main blocker was not psu_init once MMIO bypass was active.

Earlier failure path:
- FSBL Stage 2 failed with `XFSBL_ERROR_QSPI_LENGTH`.
- This happened because dual-parallel QSPI needed lane-formatted flash content.
- A single `flash.bin` was causing image-header offset corruption (for example `0xFF00FF00`).

Source locations for the length failure check:
- `zcu102_platform/zynqmp_fsbl/xfsbl_qspi.c` at `XFsbl_Qspi24Copy()` length guard.
- `zcu102_platform/zynqmp_fsbl/xfsbl_qspi.c` at `XFsbl_Qspi32Copy()` length guard.

## 3) Key Custom Files

- `qemu/hw/misc/zynqmp_pll_stub.c`
  - MMIO overlay for PLL/DDR/SERDES status reads.
  - Backend file logging to `qemu-run/qemu_backend_debug.log`.
  - Signal + atexit graceful close logic.

- `qemu/hw/misc/zynqmp_dummy_periph.c`
  - Dummy MMIO peripheral.
  - Append-only logging to `qemu-run/hooks.log`.
  - Signal + atexit graceful close logic.

- `qemu-run/run_custom_qemu.sh`
  - Unified launch script.
  - Supports `--boot-mode`, `--nor`, `--sd`, `--no-gdb`.
  - Generates dual-parallel NOR lane images from `boot/BOOT.BIN` when missing/stale.

- FSBL debug instrumentation:
  - `zcu102_platform/zynqmp_fsbl/xfsbl_main.c`
  - `zcu102_platform/zynqmp_fsbl/xfsbl_hooks.c`
  - `zcu102_platform/zynqmp_fsbl/xfsbl_config.h`

## 4) PLL/DDRC/SERDES MMIO Addresses Covered

Examples from `zynqmp_pll_stub.c` overlays:

- `0xFD1A0044` CRF PLL status
- `0xFF5E0040` CRL PLL status
- `0xFD070004` DDRC status
- `0xFD080004` DDR PHY PIR (stateful)
- `0xFD080030` DDR PHY PGSR0 (stateful)
- `0xFD0807E0`, `0xFD0809E0`, `0xFD080BE0`, `0xFD080DE0` DDR PHY DXnGSR0
- `0xFD4023E4`, `0xFD4063E4`, `0xFD40A3E4`, `0xFD40E3E4` SERDES lane PLL status

Dummy peripheral probe address used from FSBL debug:
- `0xFF3A0000` (+ `0xFF3A0004`)

## 5) NOR Flash Layout Fix (Important)

For dual-parallel QSPI, use 2 lane files:

- `flash_parallel_lo.bin` (MTD index 0)
- `flash_parallel_hi.bin` (MTD index 1)

Lane mapping logic:
- Even BOOT.BIN bytes -> lower lane file
- Odd BOOT.BIN bytes -> upper lane file
- Pad each lane image with `0xFF` up to configured chip size

This is handled automatically by `run_custom_qemu.sh` from `boot/BOOT.BIN`.

### 5.1 BOOT.BIN Splitting Implementation

The `regenerate_parallel_flash_images()` function in `run_custom_qemu.sh` performs byte-striping:

```bash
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
```

**How it works:**
1. Read entire `BOOT.BIN` into memory
2. Create two lane arrays (`lo`, `hi`), each initialized to 64MB of `0xFF`
3. For each byte at position `i` in BOOT.BIN:
   - Calculate flash position as `idx = i // 2`
   - If `i` is even: write byte to `lo[idx]`
   - If `i` is odd: write byte to `hi[idx]`
4. Write both lane files to disk

This ensures the QSPI dual-parallel controller receives correctly interleaved data on boot.

## 6) Build + Run Commands

### 6.1 Rebuild FSBL and BOOT.BIN

```bash
cd /home/adarshpatil04/workspace/zcu102_platform/zynqmp_fsbl
make -j4

cp /home/adarshpatil04/workspace/zcu102_platform/zynqmp_fsbl/fsbl_a53.elf \
   /home/adarshpatil04/workspace/boot/fsbl.elf

cd /home/adarshpatil04/workspace/boot
bootgen -arch zynqmp -image boot.bif -w -o BOOT.BIN
```

### 6.2 Run custom QEMU (backend mode, no GDB wait)

```bash
cd /home/adarshpatil04/workspace/qemu-run

# NOR mode 1 (QSPI 24-bit)
./run_custom_qemu.sh --no-gdb --nor --boot-mode 1

# NOR mode 2 (QSPI 32-bit)
./run_custom_qemu.sh --no-gdb --nor --boot-mode 2
```

### 6.3 Optional frontend GDB flow

```bash
cd /home/adarshpatil04/workspace/qemu-run
./run_custom_qemu.sh --nor --boot-mode 1
```

Script runs with `-s` and waits at reset when GDB mode is enabled.

## 7) Expected Success Markers

In UART log (`qemu-run/uart0.log`), expect:

- `Image Header Table Offset 0x8C0`
- `All Partitions Loaded`
- `Exit from FSBL`
- `Hello World`

In backend log (`qemu-run/qemu_backend_debug.log`), expect:

- `Mapped ...` lines for static/stateful PLL overlays
- `Graceful shutdown (normal exit)` on clean termination

## 8) Backend Logging and Graceful Close

### Logging behavior

- Append mode (`fopen(..., "a")`) used by custom modules.
- `fflush()` after writes.

### Graceful close behavior

- Signal handlers installed for `SIGINT`, `SIGTERM`, `SIGQUIT`, `SIGHUP`.
- `atexit()` handlers close files on normal exit.
- Launcher cleanup sends `SIGTERM` first (no immediate kill path in normal flow).

### 8.1 Graceful Close Implementation

The launcher script installs signal trap and cleanup function:

```bash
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
```

**How it works:**
1. When user presses `Ctrl+C` or script receives `SIGTERM/SIGINT/SIGQUIT/SIGHUP`, trap handler fires
2. `cleanup()` function:
   - Checks if already running (prevent double-cleanup via flag `CLEANUP_DONE`)
   - Sends `SIGTERM` (graceful signal, not `SIGKILL`) to both APU and PMU PIDs
   - Waits for both processes to terminate cleanly
   - Prints final log file statistics
   - Restores signal handlers (`trap - ...`)
   - Exits with status 0
3. QEMU backend (zynqmp_pll_stub.c, zynqmp_dummy_periph.c) have their own signal handlers that:
   - Catch SIGTERM/SIGINT
   - Call `fflush()` and `fclose()` on log file streams
   - Exit cleanly

This two-layer approach ensures logs are flushed at both launcher and QEMU backend levels.

## 9) Ctrl+X / Exit Key Path in QEMU

Default mux escape is `Ctrl-A`.

Exit command is:
- `Ctrl-A` then `x`

Source:
- `qemu/chardev/char-mux.c`
  - help text `% x    exit emulator`
  - handler calls `qmp_quit(NULL)`

So practical key sequence is not raw Ctrl+X; it is `Ctrl-A x` in mux console mode.

## 10) FSBL Debug Print Placement (for diagnosis)

Useful places:

- Stage1 entry and status:
  - `zcu102_platform/zynqmp_fsbl/xfsbl_main.c`

- psu_init hook entry/return:
  - `zcu102_platform/zynqmp_fsbl/xfsbl_hooks.c`

- boot device failure point print:
  - `zcu102_platform/zynqmp_fsbl/xfsbl_main.c` around `Boot Device Initialization failed`

- debug level toggles:
  - `zcu102_platform/zynqmp_fsbl/xfsbl_config.h`

## 11) Quick Troubleshooting Checklist

If boot regresses:

1. Confirm fresh `boot/BOOT.BIN` exists.
2. Run launcher in NOR mode and verify it regenerates lane files when needed.
3. Check `qemu-run/uart0.log` for `Image Header Table Offset` value.
   - Good: around valid small offset (for example `0x8C0`)
   - Bad: corrupted pattern (for example `0xFF00FF00`)
4. Check `qemu-run/qemu_backend_debug.log` for mapped PLL overlays.
5. Verify no stale old QEMU process is left running.

## 12) Current Status

Documented and verified:

- NOR mode 1: PASS
- NOR mode 2: PASS
- PLL MMIO bypass: ACTIVE
- File logging: ACTIVE
- Graceful close: ACTIVE
