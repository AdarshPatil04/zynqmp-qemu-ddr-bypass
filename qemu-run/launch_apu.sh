#!/bin/bash
> /home/adarshpatil04/workspace/qemu-run/hooks.log
> /home/adarshpatil04/workspace/qemu-run/uart0.log

/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -serial mon:stdio \
  -serial pty \
  -display none \
  -monitor telnet:127.0.0.1:4444,server,nowait \
  -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -global xlnx,zynqmp-boot.load-pmufw-cfg=false \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
  -device loader,file=/home/adarshpatil04/workspace/boot/fsbl.elf,cpu-num=0 \
  -drive file=/home/adarshpatil04/workspace/qemu-run/qemu_sd.img,if=sd,format=raw,index=1 \
  -boot mode=5 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  2>>/home/adarshpatil04/workspace/qemu-run/hooks.log
