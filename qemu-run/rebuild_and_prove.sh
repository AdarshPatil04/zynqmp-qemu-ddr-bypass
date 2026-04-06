#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -z "${BASH_VERSION:-}" ]]; then
    echo "[ERROR] This script requires bash. Run: bash ./rebuild_and_prove.sh [options]"
    exit 1
fi

# Rebuild + verify + proof collector for custom QEMU ZynqMP NOR/PLL flow.
# Usage:
#   ./rebuild_and_prove.sh
#   ./rebuild_and_prove.sh --proof-dir /path/to/proof_dir
#   ./rebuild_and_prove.sh --skip-fsbl-build

ROOT="/home/adarshpatil04/workspace"
QEMU="$ROOT/qemu"
RUN="$ROOT/qemu-run"
BOOT="$ROOT/boot"
FSBL_DIR="$ROOT/zcu102_platform/zynqmp_fsbl"

SKIP_FSBL_BUILD=0
PROOF_DIR=""
RUN_TIMEOUT=150

while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-fsbl-build)
            SKIP_FSBL_BUILD=1
            shift
            ;;
        --proof-dir)
            shift
            [[ $# -gt 0 ]] || { echo "[ERROR] --proof-dir requires a value"; exit 1; }
            PROOF_DIR="$1"
            shift
            ;;
        --run-timeout)
            shift
            [[ $# -gt 0 ]] || { echo "[ERROR] --run-timeout requires seconds"; exit 1; }
            RUN_TIMEOUT="$1"
            shift
            ;;
        -h|--help)
            cat <<'EOF'
Usage: ./rebuild_and_prove.sh [options]

Options:
  --skip-fsbl-build       Skip FSBL rebuild and BOOT.BIN regeneration
  --proof-dir <dir>       Use a custom proof output directory
    --run-timeout <sec>     Timeout per mode run (default: 150)
  -h, --help              Show this help
EOF
            exit 0
            ;;
        *)
            echo "[ERROR] Unknown arg: $1"
            exit 1
            ;;
    esac
done

if ! [[ "$RUN_TIMEOUT" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] --run-timeout must be a positive integer"
    exit 1
fi

timestamp="$(date +%Y%m%d_%H%M%S)"
if [[ -z "$PROOF_DIR" ]]; then
    PROOF_DIR="$RUN/proof_rebuild_$timestamp"
fi
mkdir -p "$PROOF_DIR"

log() {
    echo "[$(date +%H:%M:%S)] $*"
}

require_file() {
    [[ -f "$1" ]] || { echo "[ERROR] Missing required file: $1"; exit 1; }
}

log "Proof directory: $PROOF_DIR"

for cmd in git grep ls stat timeout sed; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "[ERROR] Missing command: $cmd"; exit 1; }
done

require_file "$QEMU/hw/misc/zynqmp_pll_stub.c"
require_file "$QEMU/hw/misc/zynqmp_dummy_periph.c"
require_file "$RUN/run_custom_qemu.sh"
require_file "$BOOT/boot.bif"

if [[ "$SKIP_FSBL_BUILD" -eq 0 ]]; then
    log "Step 1: Rebuild FSBL"
    (cd "$FSBL_DIR" && make clean && make -j4) | tee "$PROOF_DIR/01_fsbl_build.log"

    require_file "$FSBL_DIR/fsbl_a53.elf"
    cp "$FSBL_DIR/fsbl_a53.elf" "$BOOT/fsbl.elf"

    log "Step 2: Regenerate BOOT.BIN"
    (cd "$BOOT" && bootgen -arch zynqmp -image boot.bif -w -o BOOT.BIN) \
        | tee "$PROOF_DIR/02_bootgen.log"
else
    log "Skipping FSBL rebuild by request"
fi

log "Step 3: Capture repository state and source evidence"
git -C "$QEMU" status --short --branch > "$PROOF_DIR/03_qemu_status.txt"
git -C "$QEMU" diff --name-only > "$PROOF_DIR/04_qemu_changed_files.txt"

grep -nE '0xFD1A0044|0xFF5E0040|0xFD070004|0xFD080004|0xFD080030|0xFD4023E4|fopen|fflush|fclose|SIGINT|SIGTERM|SIGHUP|atexit|Graceful shutdown' \
    "$QEMU/hw/misc/zynqmp_pll_stub.c" > "$PROOF_DIR/05_pll_stub_evidence.txt"

grep -nE 'fopen|fflush|fclose|SIGINT|SIGTERM|SIGHUP|atexit|Graceful shutdown' \
    "$QEMU/hw/misc/zynqmp_dummy_periph.c" > "$PROOF_DIR/06_dummy_periph_evidence.txt"

grep -nE 'no-gdb|boot-mode|--nor|--sd|regenerate_parallel_flash_images|FLASH_LO|FLASH_HI|if=mtd,format=raw,index=0|if=mtd,format=raw,index=1|-boot "mode=' \
    "$RUN/run_custom_qemu.sh" > "$PROOF_DIR/07_launcher_evidence.txt"

log "Step 4: Capture artifact and timestamp evidence"
ls -lh "$BOOT/BOOT.BIN" "$BOOT/fsbl.elf" "$RUN/flash_parallel_lo.bin" "$RUN/flash_parallel_hi.bin" \
    > "$PROOF_DIR/08_artifacts.txt"

stat -c '%y %n' "$BOOT/BOOT.BIN" "$BOOT/fsbl.elf" "$RUN/flash_parallel_lo.bin" "$RUN/flash_parallel_hi.bin" \
    > "$PROOF_DIR/09_artifact_timestamps.txt"

log "Step 5: Fresh validation run, NOR mode 1 (timeout ${RUN_TIMEOUT}s)"
start_t=$(date +%s)
(cd "$RUN" && timeout "${RUN_TIMEOUT}s" ./run_custom_qemu.sh --no-gdb --nor --boot-mode 1 > "$PROOF_DIR/10_mode1_run.log" 2>&1 || true)
end_t=$(date +%s)
log "Mode 1 run completed in $((end_t - start_t))s"

grep -nE 'Image Header Table Offset|All Partitions Loaded|Exit from FSBL|Hello World|Graceful shutdown' \
    "$PROOF_DIR/10_mode1_run.log" "$RUN/uart0.log" "$RUN/qemu_backend_debug.log" \
    > "$PROOF_DIR/11_mode1_markers.txt"
log "Mode 1 markers written: $PROOF_DIR/11_mode1_markers.txt"

log "Step 6: Fresh validation run, NOR mode 2 (timeout ${RUN_TIMEOUT}s)"
start_t=$(date +%s)
(cd "$RUN" && timeout "${RUN_TIMEOUT}s" ./run_custom_qemu.sh --no-gdb --nor --boot-mode 2 > "$PROOF_DIR/12_mode2_run.log" 2>&1 || true)
end_t=$(date +%s)
log "Mode 2 run completed in $((end_t - start_t))s"

grep -nE 'Image Header Table Offset|All Partitions Loaded|Exit from FSBL|Hello World|Graceful shutdown' \
    "$PROOF_DIR/12_mode2_run.log" "$RUN/uart0.log" "$RUN/qemu_backend_debug.log" \
    > "$PROOF_DIR/13_mode2_markers.txt"
log "Mode 2 markers written: $PROOF_DIR/13_mode2_markers.txt"

log "Step 7: Corruption check and Ctrl-A x source proof"
if grep -n '0xFF00FF00' "$PROOF_DIR/10_mode1_run.log" "$PROOF_DIR/12_mode2_run.log" "$RUN/uart0.log" \
    > "$PROOF_DIR/14_bad_header_check.txt"; then
    echo 'Found corrupted header pattern (investigate).' >> "$PROOF_DIR/14_bad_header_check.txt"
else
    echo 'No 0xFF00FF00 found (good).' > "$PROOF_DIR/14_bad_header_check.txt"
fi

grep -nE '% x    exit emulator|qmp_quit' "$QEMU/chardev/char-mux.c" > "$PROOF_DIR/15_ctrl_ax_source.txt"

log "Step 8: Build quick summary and index"
cat > "$PROOF_DIR/16_summary.txt" <<EOF
Goal checks:
1) PLL bypass via MMIO (no instruction patching): SEE 05_pll_stub_evidence.txt
2) PLL ready/locked return behavior: SEE 05_pll_stub_evidence.txt
3) NOR flash boot mode 1+2: SEE 11_mode1_markers.txt and 13_mode2_markers.txt
4) File-based logging: SEE 05_pll_stub_evidence.txt and 06_dummy_periph_evidence.txt
5) Graceful close: SEE 11_mode1_markers.txt, 13_mode2_markers.txt, 15_ctrl_ax_source.txt

Important outputs:
- $PROOF_DIR/11_mode1_markers.txt
- $PROOF_DIR/13_mode2_markers.txt
- $PROOF_DIR/14_bad_header_check.txt
EOF

ls -1 "$PROOF_DIR" | sort > "$PROOF_DIR/00_index.txt"

log "DONE"
log "Use this proof directory: $PROOF_DIR"
