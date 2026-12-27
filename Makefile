# Out-of-tree build of the patched r8169
#   make                       for the running kernel
#   make KVER=7.0.14-36-pve    for another installed kernel
ifneq ($(KERNELRELEASE),)
obj-m := r8169.o
r8169-y := src/r8169_main.o src/r8169_firmware.o src/r8169_phy_config.o
r8169-$(CONFIG_R8169_LEDS) += src/r8169_leds.o
else
KVER ?= $(shell uname -r)
KDIR ?= /lib/modules/$(KVER)/build

modules clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) $@

.DEFAULT_GOAL := modules
.PHONY: modules clean
endif
