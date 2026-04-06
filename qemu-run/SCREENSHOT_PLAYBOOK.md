# Screenshot Playbook (Rebuild + Proof)

This playbook is designed so a new person can rerun from scratch and collect evidence with no guesswork.

## 1) One Command to Rebuild and Verify

Run from anywhere:

```bash
cd /home/adarshpatil04/workspace/qemu-run
chmod +x ./rebuild_and_prove.sh
./rebuild_and_prove.sh
```

Optional (if you do not want to rebuild FSBL and only want runtime proof):

```bash
./rebuild_and_prove.sh --skip-fsbl-build
```

The script prints the output directory at the end, like:

`/home/adarshpatil04/workspace/qemu-run/proof_rebuild_YYYYMMDD_HHMMSS`

## 2) Exact Files to Screenshot

Take screenshots in this order:

1. `01_fsbl_build.log` (or skip if used `--skip-fsbl-build`)
2. `02_bootgen.log` (or skip if used `--skip-fsbl-build`)
3. `03_qemu_status.txt`
4. `05_pll_stub_evidence.txt`
5. `07_launcher_evidence.txt`
6. `08_artifacts.txt`
7. `09_artifact_timestamps.txt`
8. `11_mode1_markers.txt`
9. `13_mode2_markers.txt`
10. `14_bad_header_check.txt`
11. `15_ctrl_ax_source.txt`
12. `16_summary.txt`

## 3) Quick Viewer Commands

Set your proof path first:

```bash
PROOF=$(ls -dt /home/adarshpatil04/workspace/qemu-run/proof_rebuild_* | head -n1)
echo "$PROOF"
```

Open key proofs:

```bash
sed -n '1,120p' "$PROOF/03_qemu_status.txt"
sed -n '1,160p' "$PROOF/05_pll_stub_evidence.txt"
sed -n '1,160p' "$PROOF/07_launcher_evidence.txt"
sed -n '1,120p' "$PROOF/11_mode1_markers.txt"
sed -n '1,120p' "$PROOF/13_mode2_markers.txt"
cat "$PROOF/14_bad_header_check.txt"
sed -n '1,80p' "$PROOF/15_ctrl_ax_source.txt"
sed -n '1,120p' "$PROOF/16_summary.txt"
```

## 4) What "Pass" Looks Like

Mode 1 and mode 2 proof files must include these markers:

- `Image Header Table Offset 0x8C0` (or valid small offset)
- `All Partitions Loaded`
- `Exit from FSBL`
- `Hello World`
- `Graceful shutdown`

Corruption check should say:

- `No 0xFF00FF00 found (good).`
