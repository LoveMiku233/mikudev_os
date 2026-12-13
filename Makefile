# MikuDev OS
BOARD ?= imx6ull
BOARDS := $(notdir $(patsubst %/board.conf,%,$(wildcard bsp/*/board.conf)))
ifneq ($(filter $(BOARDS),$(BOARD)),$(BOARD))
$(error Unknown BOARD. Available targets: $(BOARDS))
endif
BSP := bsp/$(BOARD)
include $(BSP)/board.conf
export BOARD ARCH
# Keep the kernel release stable even when shallow clones omit version tags.
export LOCALVERSION :=
TOOLCHAIN ?= /opt/arm-gnu-toolchain
export CROSS_COMPILE := $(TOOLCHAIN)/bin/$(CROSS_PREFIX)
export PATH := $(TOOLCHAIN)/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
JOBS ?= 12
BUILD := out/$(BOARD)
OUT := $(CURDIR)/$(BUILD)
K := $(MAKE) -C third_party/linux_mainline O=$(OUT)/linux
U := $(MAKE) -C $(BUILD)/uboot-source O=$(OUT)/uboot
B := $(MAKE) -C third_party/buildroot O=$(OUT)/buildroot
export BR2_DL_DIR := $(CURDIR)/out/dl
.DEFAULT_GOAL := img
.NOTPARALLEL:
.PHONY: sources linux dts uboot rootfs img usb module

SUBMODULES := linux_mainline uboot-mainline buildroot wireless-regdb
SUBMODULE_GIT := $(addprefix third_party/,$(addsuffix /.git,$(SUBMODULES)))

.PHONY: regdb
sources:
	git submodule sync --recursive
	git submodule update --init --recursive --depth 1
	cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256

$(SUBMODULE_GIT):
	git submodule update --init --depth 1 -- $(@D)

regdb: third_party/wireless-regdb/.git
	cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256

$(BUILD)/linux/.config: $(BSP)/configs/linux.config $(BSP)/board.conf | third_party/linux_mainline/.git
	mkdir -p $(BUILD)/linux
	$(K) KCONFIG_ALLCONFIG=$(CURDIR)/$< alldefconfig

linux: $(BUILD)/linux/.config regdb
	$(K) -j$(JOBS) zImage modules
	cp $(BUILD)/linux/arch/arm/boot/zImage $(BUILD)/

dts: $(BUILD)/linux/.config
	$(K) -j$(JOBS) dtbs_prepare
	bash scripts/dts.sh

.PHONY: prepare-uboot
prepare-uboot: third_party/uboot-mainline/.git
	bash scripts/prepare-uboot.sh

$(BUILD)/uboot/.config: $(BSP)/uboot/uboot.patch $(BSP)/board.conf | prepare-uboot
	$(U) $(UBOOT_DEFCONFIG)

uboot: $(BUILD)/uboot/.config
	$(U) -j$(JOBS) all
	cp $(BUILD)/uboot/$(UBOOT_IMAGE) $(BUILD)/
	cp $(BSP)/usb/$(USB_LIST) $(BUILD)/

$(BUILD)/buildroot/.config: $(BSP)/configs/buildroot.config configs/busybox.config $(BSP)/board.conf | third_party/buildroot/.git
	mkdir -p $(BUILD)
	sed 's|@TOOLCHAIN@|$(TOOLCHAIN)|g' $< > $(BUILD)/buildroot.defconfig
	$(B) BR2_DEFCONFIG=$(OUT)/buildroot.defconfig defconfig

rootfs: $(BUILD)/buildroot/.config
	$(B) -j$(JOBS)

img: linux dts uboot rootfs
	bash scripts/image.sh

module: linux
	test -n "$(DRIVER)" && test -f "$(DRIVER)/Makefile"
	$(K) M=$(abspath $(DRIVER)) modules
	python3 scripts/compdb.py $(APP_FLAGS)

usb: uboot
	cd $(BUILD) && uuu $(USB_LIST)

.PHONY: app clangd
APP ?= apps/01_hello
APP_FLAGS := -std=gnu11 -Wall -Wextra -O2 -mcpu=$(CPU) -mfpu=$(FPU) -mfloat-abi=hard
app:
	mkdir -p $(BUILD)/apps
	$(CROSS_COMPILE)gcc $(APP_FLAGS) $(APP)/*.c -o $(BUILD)/apps/$(notdir $(APP))

clangd: linux
	python3 scripts/compdb.py $(APP_FLAGS)

.PHONY: boards
boards:
	@printf "%s\n" $(BOARDS)
