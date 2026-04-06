setws /home/adarshpatil04/workspace/qemu-run/vitis_ws
# Create the FSBL application from the hardware definition
# REPLACE THE XSA PATH BELOW WITH YOUR ACTUAL .xsa FILE
app create -name qemu_fsbl -hw /home/adarshpatil04/workspace/zcu102_platform/hw/zcu102.xsa -os standalone -proc psu_cortexa53_0 -template "Zynq MP FSBL"
# Inject the QEMU macro to skip DDR training
app config -name qemu_fsbl -add compiler-misc {-DZYNQMP_FSBL_FOR_QEMU}
# Build it
app build -name qemu_fsbl
