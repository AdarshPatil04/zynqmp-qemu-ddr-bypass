#!/bin/bash
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M xlnx-zcu102 \
  -m 4G \
  -serial mon:stdio \
  -display none \
  -nographic \
  -audio none \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -device loader,file=/home/adarshpatil04/workspace/boot/zynqmp_pmufw.elf \
  -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw,index=0 \
  -boot mode=1
