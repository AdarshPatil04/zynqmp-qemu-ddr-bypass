#!/bin/bash
cd /home/adarshpatil04/workspace/qemu-run
rm -f BOOT.bin qemu_sd.img

bootgen -image /home/adarshpatil04/workspace/boot/boot.bif \
        -arch zynqmp -o BOOT.bin

dd if=/dev/zero of=qemu_sd.img bs=256M count=1
mkfs.vfat -F 32 qemu_sd.img
mcopy -i qemu_sd.img BOOT.bin ::/
echo "SD image ready"
