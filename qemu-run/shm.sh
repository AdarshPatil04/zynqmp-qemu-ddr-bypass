#!/bin/bash
# Clean up any old sockets
rm -f /tmp/qemu-shm/qemu-rport-_pmu@0
# Create a 4MB shared memory file
dd if=/dev/zero of=/tmp/qemu-shm/qemu-shm bs=1M count=4
