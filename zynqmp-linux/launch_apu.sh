#!/bin/bash
> /home/adarshpatil04/workspace/zynqmp-linux/hooks.log
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -serial mon:stdio \
  -serial /dev/null \
  -display none \
  -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/system.dtb,addr=0x100000,force-raw=on \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/bl31.elf,cpu-num=0 \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/u-boot.elf \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/Image,addr=0x200000,force-raw=on \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/ramdisk.cpio.gz.u-boot,addr=0x4000000,force-raw=on \
  -drive if=sd,format=raw,index=1,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/rootfs.ext4 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  2>/home/adarshpatil04/workspace/zynqmp-linux/hooks.log
