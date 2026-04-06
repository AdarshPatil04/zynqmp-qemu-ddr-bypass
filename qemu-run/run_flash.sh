#!/bin/bash
killall qemu-system-microblazeel qemu-system-aarch64 2>/dev/null
sleep 2

WD=/home/adarshpatil04/workspace/qemu-run
BOOT=/home/adarshpatil04/workspace/boot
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
  -M arm-generic-fdt \
  -m 4G \
  -dtb $WD/zcu102-arm-fixed.dtb \
  -chardev file,id=serial0,path=$WD/uart0.log \
  -chardev file,id=serial1,path=$WD/uart1.log \
  -serial chardev:serial0 \
  -serial chardev:serial1 \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=false \
  -machine-path $WD \
  -device loader,file=$BOOT/fsbl.elf,cpu-num=0 \
  -device loader,file=$BOOT/hello_a53.elf \
  -drive file=$WD/flash.bin,if=mtd,format=raw \
  -display none \
  2>>$WD/hooks.log &

sleep 180
echo "=== hooks.log ===" && cat $WD/hooks.log
echo "=== uart0.log ===" && cat $WD/uart0.log
killall qemu-system-aarch64 qemu-system-microblazeel 2>/dev/null
