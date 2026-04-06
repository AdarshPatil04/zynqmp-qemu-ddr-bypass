#!/bin/bash
# Clear old hooks
> /home/adarshpatil04/workspace/qemu-run/hooks.log

# Use the EXACT binary we just compiled
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -m 4G \
  -serial mon:stdio \
  -display none \
  -nographic \
  -audio none \
  -machine-path /tmp/qemu-shm \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
  -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw,index=0 \
  -boot mode=1
