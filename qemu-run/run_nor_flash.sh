#!/bin/bash
pkill -f qemu-system 2>/dev/null
sleep 1
rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /dev/shm/qemu_ddr
truncate -s 4G /dev/shm/qemu_ddr

WD=/home/adarshpatil04/workspace/qemu-run
BOOT=/home/adarshpatil04/workspace/boot
MYQEMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64
MYPMU=/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel

> $WD/hooks.log
> $WD/uart0.log

# PMU
$MYPMU \
  -M microblaze-fdt \
  -serial /dev/null -serial /dev/null \
  -display none -nographic \
  -hw-dtb $WD/zynqmp-qemu-multiarch-pmu.dtb \
  -kernel /opt/Xilinx/2025.2/data/emulation/dtbs/zynqmp/pmu_rom_qemu_sha3.elf \
  -device loader,file=$BOOT/zynqmp_pmufw.elf \
  -device loader,addr=0xfd1a0074,data=0x01011003,data-len=4 \
  -device loader,addr=0xfd1a007c,data=0x01010f03,data-len=4 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm > /tmp/pmu.log 2>&1 &

sleep 3

# APU - NOR flash boot mode=1
$MYQEMU \
  -M arm-generic-fdt \
  -chardev file,id=serial0,path=$WD/uart0.log \
  -serial chardev:serial0 \
  -serial /dev/null \
  -display none -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -hw-dtb $WD/zynqmp-qemu-multiarch-arm-custom.dtb \
  -device loader,file=$BOOT/fsbl.elf,cpu-num=0 \
  -drive file=$WD/flash.bin,if=mtd,format=raw \
  -boot mode=1 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  -s -S \
  >> $WD/hooks.log 2>&1 &

sleep 2

# GDB to skip PLL and run
/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb \
  -batch \
  -ex "set remotetimeout 60" \
  -ex "target remote :1234" \
  -ex "b main" \
  -ex "continue" \
  -ex "b XFsbl_Exit" \
  -ex "continue" \
  -ex "set \$pc = 0x10000000" \
  -ex "continue" \
  -ex "detach" \
  $BOOT/fsbl.elf 2>/dev/null

echo "=== hooks.log ===" && cat $WD/hooks.log
echo "=== uart0.log ===" && cat $WD/uart0.log
pkill -f qemu-system 2>/dev/null
