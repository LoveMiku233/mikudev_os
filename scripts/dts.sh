#!/usr/bin/env bash
# Match Kbuild's preprocessing and use the kernel's own device tree compiler.
set -euo pipefail
source scripts/board.sh
kernel=third_party/linux_mainline
imx=$kernel/arch/$ARCH/boot/dts/$DTS_VENDOR
inc=$kernel/scripts/dtc/include-prefixes
gcc -E -nostdinc -I "$inc" -I "$imx" -undef -D__DTS__ -x assembler-with-cpp \
    "$BSP/dts/$DTS_NAME.dts" -o "$OUT/$DTS_NAME.dts.tmp"
"$OUT/linux/scripts/dtc/dtc" -b 0 -i "$BSP/dts" -i "$imx" -i "$inc" \
    -Wno-unique_unit_address -Wno-unit_address_vs_reg -Wno-avoid_unnecessary_addr_size \
    -Wno-alias_paths -Wno-interrupt_map -Wno-simple_bus_reg \
    -o "$OUT/$DTS_NAME.dtb" "$OUT/$DTS_NAME.dts.tmp"
