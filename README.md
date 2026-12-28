# r8169 for the Realtek RTL8127ATF (10GbE SFP+)

Patched Linux `r8169` driver for the fibre version of the RTL8127: PCI ID `10ec:8127`, revision `08`.
Based on the driver in Proxmox kernel `7.0.14-36-pve`.

The stock driver sets this card up like the copper RTL8127A. This version uses the fibre microcode and
settings from Realtek's own `r8127` driver (11.017.02). The aim is to make PCIe ASPM L1 usable, so the CPU
can reach deep package sleep states.

> **Experimental.** Tested on one machine, and long-term stability with L1 enabled is not proven yet. Others
> have reported lost links and system hangs with L1 on this chip. Have another way into the machine.

> **L1.1 needs a slot with a working CLKREQ#.** Without one, the card dropped off the PCIe bus within a second of
> turning L1.1 on, and only a reboot brought it back. L1.1 is off by default (`link/l1_1_aspm`) and is not checked for
> you. L1.2 is kept off with the kernel's default ASPM policy: it lost packets when a burst reached a sleeping link.

> **Keep clock power management off while L1 is on** (`link/clkpm`, the default here). With both on, the card lost
> received packets and receiving fell from 8.7 to 2.7 Gbit/s on the test machine.

## Changes

- Fibre MAC microcode, loaded from `rtl_nic/rtl8127atf-1.fw`. Without that file the driver uses the stock firmware.
- PCIe PHY values, SerDes reset, Rx FIFO thresholds, Rx DMA burst and read request size as in `r8127`.
- PCIe receive FIFO protection off at 5G and 10G.
- Chip reset on every link-up, and no runtime suspend while the interface is up.
- L1 and L1.1 stay off by default, but `link/l1_aspm` and `link/l1_1_aspm` can turn them on even if the BIOS left them
  off.
- While packets flow, the card's own ASPM L1 bit is off; 10 ms after traffic slows down it is on again. Otherwise the
  link sleeps between packets and the Rx FIFO overflows (2.8 instead of 8.7 Gbit/s with L1.1 on the test machine).
- Realtek's LTR latency fix (netdev, 2026-12-18).
- Checksum offload and TSO with Realtek's new Tx descriptor format (netdev, 2026-12-18), also on interfaces with a
  jumbo MTU and for bridged guest traffic. Off by default.
- 1024 Tx and Rx descriptors, and the Tx descriptor fetch number from `r8127`.
- Up to 8 receive queues, spread over the CPU cores (mainline commits from October 2026, ported to 7.0). On the test
  machine this ended short bursts of missed packets when receiving at close to line rate.
- Delayed Tx interrupts with the value from `r8127`, for less CPU load when sending.

There is one commit per change on top of the unmodified driver.

## Build

Needs the headers of the target kernel. The source follows the 7.0 kernel series and may not build on others.

```sh
make
```

## Try it

This replaces the running network driver, so the link drops for a moment. Nothing is installed for boot: a
reboot brings the stock driver back.

```sh
cp firmware/rtl8127atf-1.fw /lib/firmware/rtl_nic/
rmmod r8169 && insmod ./r8169.ko
```

`ethtool -i <interface>` should then show firmware `rtl8127atf-1_0.0.1`. Bridges and addresses on the
interface have to be set up again, for example with `ifreload -a`.

To allow L1, write the setting and read it back:

```sh
echo 1 > /sys/bus/pci/devices/<address>/link/l1_aspm
cat /sys/bus/pci/devices/<address>/link/l1_aspm
```

The same works for L1.1 with `link/l1_1_aspm`, if the slot supports it. While there is traffic, `lspci` shows L1
disabled on the card; that is the driver, and the setting is kept.

To use checksum offload and TSO:

```sh
ethtool -K <interface> tx on tso on
```

## License

The driver is GPL-2.0-only, like the kernel. The firmware file combines the PHY part of `rtl8127a-1.fw` from
linux-firmware with the MAC microcode from Realtek's GPL `r8127` driver; see `firmware/LICENSE`.
