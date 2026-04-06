#!/bin/bash
pkill -f qemu-system 2>/dev/null
rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /dev/shm/qemu_ddr
truncate -s 4G /dev/shm/qemu_ddr

# Start PMU in background, redirect to file
/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel \
  -M microblaze-fdt \
  -serial /dev/null \
  -serial /dev/null \
  -display none \
  -nographic \
  -hw-dtb /home/adarshpatil04/workspace/zynqmp-linux/images/linux/zynqmp-qemu-multiarch-pmu.dtb \
  -kernel /home/adarshpatil04/workspace/zynqmp-linux/images/linux/pmu_rom_qemu_sha3.elf \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/pmufw.elf \
  -device loader,addr=0xfd1a0074,data=0x01011003,data-len=4 \
  -device loader,addr=0xfd1a007c,data=0x01010f03,data-len=4 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm > /tmp/pmu.log 2>&1 &

echo "Waiting for PMU..."
sleep 3

# Start APU with GDB server
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64 \
  -M arm-generic-fdt \
  -chardev file,id=serial0,path=/home/adarshpatil04/workspace/qemu-run/uart0.log \
  -serial chardev:serial0 \
  -serial /dev/null \
  -display none \
  -nographic \
  -global xlnx,zynqmp-boot.cpu-num=0 \
  -global xlnx,zynqmp-boot.use-pmufw=true \
  -global xlnx,zynqmp-boot.load-pmufw-cfg=false \
  -hw-dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-qemu-multiarch-arm-custom.dtb \
  -device loader,file=/home/adarshpatil04/workspace/boot/fsbl.elf,cpu-num=0 \
  -device loader,file=/home/adarshpatil04/workspace/boot/hello_a53.elf \
  -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw \
  -boot mode=1 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm \
  -s -S \
  > /home/adarshpatil04/workspace/qemu-run/hooks.log 2>&1 &

echo "Waiting for APU GDB server..."
sleep 3

# GDB to debug where FSBL gets stuck
/opt/Xilinx/2025.2/gnu/aarch64/lin/aarch64-none/bin/aarch64-none-elf-gdb \
  -batch \
  -ex "set remotetimeout 30" \
  -ex "target remote :1234" \
  -ex "b main" \
  -ex "continue" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "n" \
  -ex "info reg pc" \
  -ex "bt" \
  /home/adarshpatil04/workspace/boot/fsbl.elf 2>&1

echo "=== uart0.log ==="
cat /home/adarshpatil04/workspace/qemu-run/uart0.log

pkill -f qemu-system
