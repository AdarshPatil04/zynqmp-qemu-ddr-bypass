setws /home/adarshpatil04/workspace/qemu-run/vitis_ws
app config -name qemu_fsbl -add compiler-misc {-DZYNQMP_FSBL_FOR_QEMU}
app build -name qemu_fsbl
