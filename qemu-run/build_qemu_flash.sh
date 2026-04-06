#!/bin/bash
source /opt/Xilinx/2025.2/Vitis/settings64.sh

echo "--- Creating FSBL Project ---"
cat << 'TCL_EOF' > create_fsbl.tcl
setws /home/adarshpatil04/workspace/qemu-run/vitis_ws
app create -name qemu_fsbl -hw /home/adarshpatil04/workspace/zcu102_platform/hw/zcu102.xsa -os standalone -proc psu_cortexa53_0 -template "Zynq MP FSBL"
TCL_EOF
xsct create_fsbl.tcl

echo "--- Patching FSBL Source Code (Bypassing Hardware Init) ---"
# This rewrites the C code to skip the function that causes the GTR panics
sed -i 's/Status = psu_init();/Status = XFSBL_SUCCESS;/g' /home/adarshpatil04/workspace/qemu-run/vitis_ws/qemu_fsbl/src/xfsbl_hooks.c

echo "--- Compiling Patched FSBL ---"
cat << 'TCL_EOF' > compile_fsbl.tcl
setws /home/adarshpatil04/workspace/qemu-run/vitis_ws
app config -name qemu_fsbl -add compiler-misc {-DZYNQMP_FSBL_FOR_QEMU}
app build -name qemu_fsbl
TCL_EOF
xsct compile_fsbl.tcl

echo "--- Generating BOOT.BIN ---"
cat << 'BIF_EOF' > qemu_boot.bif
the_ROM_image:
{
    [bootloader, destination_cpu=a53-0] /home/adarshpatil04/workspace/qemu-run/vitis_ws/qemu_fsbl/Debug/qemu_fsbl.elf
    [destination_cpu=a53-0] /home/adarshpatil04/workspace/boot/hello_a53.elf
}
BIF_EOF
bootgen -arch zynqmp -image qemu_boot.bif -w -o /home/adarshpatil04/workspace/qemu-run/BOOT.BIN

echo "--- Preparing 64MB QSPI Flash ---"
cp /home/adarshpatil04/workspace/qemu-run/BOOT.BIN /home/adarshpatil04/workspace/qemu-run/flash.bin
truncate -s 64M /home/adarshpatil04/workspace/qemu-run/flash.bin
echo "Done."
