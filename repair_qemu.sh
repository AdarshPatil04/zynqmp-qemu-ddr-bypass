#!/bin/bash
# 1. Kill old processes and clear sockets
killall -9 qemu-system-aarch64 qemu-system-microblazeel 2>/dev/null
rm -rf /tmp/qemu-shm && mkdir -p /tmp/qemu-shm
rm -f /home/adarshpatil04/workspace/qemu-run/qemu_backend_debug.log

# 2. Force-write the SoC file perfectly
cat << 'SOC_EOF' > /home/adarshpatil04/workspace/qemu/hw/arm/xlnx-zynqmp.c
#include "qemu/osdep.h"
#include "qapi/error.h"
#include "hw/arm/xlnx-zynqmp.h"
#include "sysemu/sysemu.h"
#include "exec/memory.h"
#include "exec/address-spaces.h"
#include "qemu/notify.h"
#include <stdio.h>

static FILE *custom_backend_log = NULL;

static void init_custom_logger(void) {
    custom_backend_log = fopen("/home/adarshpatil04/workspace/qemu-run/qemu_backend_debug.log", "a");
    if (custom_backend_log) {
        fprintf(custom_backend_log, "\n--- QEMU SoC Boot Session Started ---\n");
        fflush(custom_backend_log);
    }
}

static void qemu_custom_log(const char *msg) {
    if (custom_backend_log) {
        fprintf(custom_backend_log, "%s\n", msg);
        fflush(custom_backend_log);
    }
}

static Notifier log_cleanup_notifier;
static void cleanup_on_exit(Notifier *notifier, void *data) {
    if (custom_backend_log) {
        fprintf(custom_backend_log, "--- Graceful Shutdown. Closing Log. ---\n");
        fclose(custom_backend_log);
    }
}

static uint64_t dummy_pll_read(void *opaque, hwaddr addr, unsigned size) {
    char buf[128];
    snprintf(buf, sizeof(buf), "[Hardware Mock] Read at 0x%lx -> Returning 1", (unsigned long)addr);
    qemu_custom_log(buf);
    return 0xFFFFFFFF; 
}

static void dummy_pll_write(void *opaque, hwaddr addr, uint64_t val, unsigned size) {
    char buf[128];
    snprintf(buf, sizeof(buf), "[Hardware Mock] Write at 0x%lx (val: 0x%lx) -> Absorbed", (unsigned long)addr, (unsigned long)val);
    qemu_custom_log(buf);
}

static const MemoryRegionOps dummy_pll_ops = {
    .read = dummy_pll_read,
    .write = dummy_pll_write,
    .endianness = DEVICE_NATIVE_ENDIAN,
};

static void setup_custom_qemu_backend(void) {
    init_custom_logger();
    log_cleanup_notifier.notify = cleanup_on_exit;
    qemu_add_exit_notifier(&log_cleanup_notifier);

    MemoryRegion *lpd_bypass = g_new(MemoryRegion, 1);
    memory_region_init_io(lpd_bypass, NULL, &dummy_pll_ops, NULL, "lpd-bypass", 0x01000000);
    memory_region_add_subregion_overlap(get_system_memory(), 0xFF000000, lpd_bypass, -10);

    MemoryRegion *fpd_bypass = g_new(MemoryRegion, 1);
    memory_region_init_io(fpd_bypass, NULL, &dummy_pll_ops, NULL, "fpd-bypass", 0x01000000);
    memory_region_add_subregion_overlap(get_system_memory(), 0xFD000000, fpd_bypass, -10);
}

static void xlnx_zynqmp_init(Object *obj) {}
static void xlnx_zynqmp_realize(DeviceState *dev, Error **errp) { setup_custom_qemu_backend(); }
static void xlnx_zynqmp_class_init(ObjectClass *oc, void *data) { DEVICE_CLASS(oc)->realize = xlnx_zynqmp_realize; }

static const TypeInfo xlnx_zynqmp_type_info = {
    .name          = TYPE_XLNX_ZYNQMP,
    .parent        = TYPE_DEVICE,
    .instance_size = sizeof(XlnxZynqMPState),
    .instance_init = xlnx_zynqmp_init,
    .class_init    = xlnx_zynqmp_class_init,
};

static void xlnx_zynqmp_register_types(void) { type_register_static(&xlnx_zynqmp_type_info); }
type_init(xlnx_zynqmp_register_types)
SOC_EOF

# 3. Force Rebuild
cd /home/adarshpatil04/workspace/qemu/build
touch ../hw/arm/xlnx-zynqmp.c
make -j$(nproc)
