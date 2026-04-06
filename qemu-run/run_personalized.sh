#!/bin/bash
killall qemu-system-microblazeel qemu-system-aarch64 2>/dev/null
sleep 2

WD=/home/adarshpatil04/workspace/qemu-run
BOOT=/home/adarshpatil04/workspace/boot
GDB=/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb
MYQEMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64
VITISMU=/opt/Xilinx/2025.2/data/emulation/qemu/comp/qemu/sysroots/x86_64-petalinux-linux/usr/bin

rm -f $WD/*.log $WD/qemu-rport-*
> $WD/hooks.log
> $WD/uart0.log

$VITISMU/qemu-system-microblazeel \
  -M microblaze-fdt \
  -dtb $WD/zynqmp-pmu.dtb \
  -kernel $BOOT/zynqmp_pmufw.elf \
  -display none \
  -machine-path $WD 2>/dev/null &

sleep 8

$MYQEMU \
  -M xlnx-zcu102 \
  -m 2G \
  -device loader,file=$BOOT/fsbl.elf,cpu-num=0 \
  -device loader,file=$BOOT/hello_a53.elf \
  -chardev file,id=serial0,path=$WD/uart0.log \
  -serial chardev:serial0 \
  -machine-path $WD \
  -display none \
  -s -S \
  2>>$WD/hooks.log &

sleep 2

# GDB: write to peripheral IMMEDIATELY on connect (proven in Image 1)
# then also wait for XFsbl_Exit to redirect to hello_a53
$GDB -batch \
  -ex "set remotetimeout 120" \
  -ex "target remote :1234" \
  -ex "set {int}0xA0010000 = 0xDEADBEEF" \
  -ex "set {int}0xA0010004 = 0xCAFEBABE" \
  -ex "x/1xw 0xA0010000" \
  -ex "x/1xw 0xA0010004" \
  -ex "b XFsbl_Exit" \
  -ex "continue" \
  -ex "set \$pc = 0x10000000" \
  -ex "continue" \
  -ex "detach" \
  $BOOT/fsbl.elf 2>/dev/null

echo "=== hooks.log ===" && cat $WD/hooks.log
echo "=== uart0.log ===" && cat $WD/uart0.log
killall qemu-system-aarch64 qemu-system-microblazeel 2>/dev/null
