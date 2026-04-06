#!/bin/bash
/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel \
  -M microblaze-fdt \
  -serial mon:stdio \
  -serial /dev/null \
  -display none \
  -nographic \
  -hw-dtb /home/adarshpatil04/workspace/zynqmp-linux/images/linux/zynqmp-qemu-multiarch-pmu.dtb \
  -kernel /home/adarshpatil04/workspace/zynqmp-linux/images/linux/pmu_rom_qemu_sha3.elf \
  -device loader,file=/home/adarshpatil04/workspace/zynqmp-linux/images/linux/pmufw.elf \
  -device loader,addr=0xfd1a0074,data=0x01011003,data-len=4 \
  -device loader,addr=0xfd1a007c,data=0x01010f03,data-len=4 \
  -mem-path /dev/shm/qemu_ddr -m 4G \
  -machine-path /tmp/qemu-shm
