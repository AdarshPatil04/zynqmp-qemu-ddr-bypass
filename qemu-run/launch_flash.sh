#!/bin/bash
> /home/adarshpatil04/workspace/qemu-run/hooks.log
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -serial mon:stdio \
  -serial /dev/null \
  -display none \
  -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=false \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zcu102-arm-fixed.dtb \
  -device loader,file=/home/adarshpatil04/workspace/boot/fsbl.elf,cpu-num=0 \
  -device loader,file=/home/adarshpatil04/workspace/boot/hello_a53.elf \
  -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  2>/home/adarshpatil04/workspace/qemu-run/hooks.log
