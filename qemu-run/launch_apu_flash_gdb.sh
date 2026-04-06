#!/bin/bash
> /home/adarshpatil04/workspace/qemu-run/hooks.log
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -serial mon:stdio \
  -serial pty \
  -display none \
  -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
  -device loader,file=/home/adarshpatil04/workspace/boot/fsbl.elf,cpu-num=0 \
  -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw \
  -boot mode=1 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  -s \
  2>/home/adarshpatil04/workspace/qemu-run/hooks.log &
sleep 10
GDB=/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb
$GDB -batch \
  -ex "target remote :1234" \
  -ex "bt" \
  -ex "info reg pc lr" \
  -ex "x/5i \$pc" \
  /home/adarshpatil04/workspace/boot/fsbl.elf 2>&1
pkill -f qemu-system
