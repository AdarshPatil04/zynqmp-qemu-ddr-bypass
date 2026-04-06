#!/bin/bash
cd /home/adarshpatil04/workspace/qemu-run
> hooks.log

/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64   -M xlnx-zcu102 -m 2G -display none -s -S   2>>hooks.log &

sleep 1

/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb   -batch   -ex "set remotetimeout 30"   -ex "target remote :1234"   -ex "set {int}0xA0010000 = 0xDEADBEEF"   -ex "set {int}0xA0010004 = 0xCAFEBABE"   -ex "x/1xw 0xA0010000"   -ex "x/1xw 0xA0010004"   -ex "detach" 2>/dev/null

echo "=== hooks.log ==="
cat hooks.log
killall qemu-system-aarch64 2>/dev/null
