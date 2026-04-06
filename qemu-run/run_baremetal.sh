#!/bin/bash
cd /home/adarshpatil04/workspace/qemu-run

> hooks.log
> uart0.log
mkdir -p /tmp/qemu-zynqmp

# Start PMU first
/home/adarshpatil04/workspace/qemu/build/qemu-system-microblazeel   -M microblaze-fdt   -dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-pmu.dtb   -kernel /home/adarshpatil04/workspace/boot/zynqmp_pmufw.elf   -display none   -machine-path /tmp/qemu-zynqmp   2>>hooks.log &

PMU_PID=$!
echo "PMU started PID=$PMU_PID"
echo "Waiting 15 seconds for PMU to be ready..."
sleep 15

# Start APU
/home/adarshpatil04/workspace/qemu/build/qemu-system-aarch64   -M arm-generic-fdt   -m 2G   -dtb /home/adarshpatil04/workspace/qemu-run/zynqmp-arm.dtb   -drive file=/home/adarshpatil04/workspace/qemu-run/flash.bin,if=mtd,format=raw   -chardev file,id=serial0,path=/home/adarshpatil04/workspace/qemu-run/uart0.log   -serial chardev:serial0   -display none   -machine-path /tmp/qemu-zynqmp   2>>hooks.log &

APU_PID=$!
echo "APU started PID=$APU_PID"
echo "Waiting 60 seconds for boot..."
sleep 60

echo "=== hooks.log ==="
cat hooks.log
echo "=== uart0.log ==="
cat uart0.log

kill $PMU_PID $APU_PID 2>/dev/null
