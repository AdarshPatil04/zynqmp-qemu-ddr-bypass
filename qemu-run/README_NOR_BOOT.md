# ZynqMP NOR Boot Setup - Complete Solution

## 📁 Files You Have

All files are located in `/home/adarshaptil04/workspace/qemu-run/`:

| File | Purpose |
|------|---------|
| **nor_boot_manual.sh** | ✅ **RECOMMENDED** - Executable script, does everything |
| **QUICK_START.md** | Quick reference (start here!) |
| **NOR_RAW_COMMANDS.md** | Detailed command breakdown if running manually |
| **CUSTOM_QEMU_NOR_PLL_GUIDE.md** | Full architecture & implementation details |

## 🚀 How to Run (Choose One)

### Option 1: Simple (Recommended)
```bash
cd ~/workspace/qemu-run
./nor_boot_manual.sh
```

### Option 2: Understand First
Read [QUICK_START.md](QUICK_START.md) for a 2-minute overview.

### Option 3: Detailed Manual Control
See [NOR_RAW_COMMANDS.md](NOR_RAW_COMMANDS.md) for copy-paste commands.

### Option 4: Deep Dive Architecture
Read [CUSTOM_QEMU_NOR_PLL_GUIDE.md](CUSTOM_QEMU_NOR_PLL_GUIDE.md) to understand everything.

## ✅ What The Script Does

When you run `./nor_boot_manual.sh`, it:

1. **Cleans up** previous sessions and shared memory
2. **Splits BOOT.BIN** into dual-parallel QSPI lanes:
   - Even bytes → `flash_parallel_lo.bin`
   - Odd bytes → `flash_parallel_hi.bin`
   - Both padded with 0xFF to 64MB
3. **Starts PMU** (MicroBlaze firmware, background)
4. **Starts APU** (FSBL + user code, background)
5. **Installs signal trap** for graceful Ctrl+C shutdown
6. **Monitors** both processes until you press Ctrl+C

## 📊 What You'll See

### During Boot (uart0.log):
```
Image Header Table Offset 0x8C0
All Partitions Loaded
Exit from FSBL
Hello World
```

### Backend Logs (qemu_backend_debug.log):
```
[PLL-BYPASS] Mapped PLL/DDR/SERDES registers
[PLL-BYPASS] Ready to boot...
```

## 🛑 Graceful Shutdown

Simply press **Ctrl+C** in the terminal running the script:

```bash
Ctrl+C
# Output:
# [LAUNCH] Graceful shutdown...
# [LAUNCH] Sending SIGTERM to APU...
# [LAUNCH] Sending SIGTERM to PMU...
# [LAUNCH] All QEMU processes stopped.
# [LAUNCH] Log files saved:
#   xxx lines in qemu_backend_debug.log
#   xxx lines in hooks.log
#   xxx lines in uart0.log
```

## 🔧 Customize Boot Mode

Edit the script to change QSPI boot mode:

```bash
# Default: mode 1 (QSPI 24-bit)
BOOT_MODE=1

# Change to: mode 2 (QSPI 32-bit)
BOOT_MODE=2
```

Then save and re-run: `./nor_boot_manual.sh`

## 📋 Checklist

- [ ] You're in `/home/adarshaptil04/workspace/qemu-run/`
- [ ] `nor_boot_manual.sh` exists and is executable (`ls -l nor_boot_manual.sh`)
- [ ] QEMU is built (`ls -l ../qemu/build/qemu-system-aarch64`)
- [ ] BOOT.BIN exists (`ls -l ../boot/BOOT.BIN`)
- [ ] Run: `./nor_boot_manual.sh`
- [ ] See "Hello World" in uart0.log

## 🐛 Troubleshooting

**Script not found:**
```bash
chmod +x nor_boot_manual.sh
```

**QEMU binaries missing:**
```bash
cd ~/workspace/qemu
make -j4
```

**BOOT.BIN not found:**
```bash
cd ~/workspace && bootgen -arch zynqmp -image boot/boot.bif -w -o boot/BOOT.BIN
```

**Lane files have bad offset (0xFF00FF00):**
```bash
# Delete and regenerate:
rm -f qemu-run/flash_parallel_*.bin
./nor_boot_manual.sh  # Will recreate
```

## 📚 Learn More

- **Quick overview:** [QUICK_START.md](QUICK_START.md)
- **Detailed commands:** [NOR_RAW_COMMANDS.md](NOR_RAW_COMMANDS.md)
- **Deep architecture:** [CUSTOM_QEMU_NOR_PLL_GUIDE.md](CUSTOM_QEMU_NOR_PLL_GUIDE.md)

## ✨ Key Features

✅ **Graceful shutdown** - Uses signal traps, not SIGKILL  
✅ **Automatic lane splitting** - Proper dual-parallel QSPI format  
✅ **PLL bypass** - MMIO overlays prevent polling hangs  
✅ **File logging** - All output goes to files, not stderr  
✅ **Error handling** - Validation before starting QEMU  
✅ **Clean logs** - Fresh start each time (no garbage)

---

**Ready?** Run: `./nor_boot_manual.sh`
