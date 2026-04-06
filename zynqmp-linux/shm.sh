#!/bin/bash
rm -f /dev/shm/qemu_ddr
rm -rf /tmp/qemu-shm
truncate -s 4G /dev/shm/qemu_ddr
mkdir -p /tmp/qemu-shm
echo "Shared memory ready"
