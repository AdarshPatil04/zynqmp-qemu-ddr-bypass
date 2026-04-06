# NOR Boot Quick Start

## One-Line Execution (Recommended)

```bash
cd /home/adarshpatil04/workspace/qemu-run && ./nor_boot_manual.sh
```

That's it! The script does everything:
- ✅ Cleanup previous sessions
- ✅ Split BOOT.BIN into dual-parallel lanes
- ✅ Start PMU (MicroBlaze)
- ✅ Start APU (AArch64)
- ✅ Gracefully shutdown on Ctrl+C

## View Logs in Another Terminal

```bash
# Terminal 2 or 3:
tail -f /home/adarshpatil04/workspace/qemu-run/uart0.log
```

## To Switch Boot Modes

Edit the script:
```bash
# Open with editor:
nano /home/adarshpatil04/workspace/qemu-run/nor_boot_manual.sh

# Change this line:
BOOT_MODE=1    # mode 1 = QSPI 24-bit
BOOT_MODE=2    # mode 2 = QSPI 32-bit
```

Then re-run:
```bash
./nor_boot_manual.sh
```

## Graceful Exit

```bash
# Press Ctrl+C in the terminal running the script
Ctrl+C

# Script will:
# 1. Send SIGTERM to APU and PMU
# 2. Wait for clean shutdown
# 3. Print log statistics
# 4. Exit
```

## Boot Success Markers

Look for these in `uart0.log`:
```
Image Header Table Offset 0x8C0
All Partitions Loaded
Exit from FSBL
Hello World
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| "Command not found: qemu-system-aarch64" | Make sure QEMU is built: `cd qemu && make -j4` |
| "BOOT.BIN not found" | Run from `/home/adarshpatil04/workspace/boot/` directory |
| Processes don't exit on Ctrl+C | Script trap may not be active; check `nor_boot_manual.sh` was executed with `bash`, not `sh` |
| Lane files not generated | Ensure `python3` is installed: `which python3` |
| FSBL stage 2 fails with 0xFF00FF00 offset | Lane file corruption; delete lane files and re-run script |

---

## Full Documentation

For detailed explanation of each step, see: [NOR_RAW_COMMANDS.md](NOR_RAW_COMMANDS.md)

For architecture details, see: [CUSTOM_QEMU_NOR_PLL_GUIDE.md](CUSTOM_QEMU_NOR_PLL_GUIDE.md)
