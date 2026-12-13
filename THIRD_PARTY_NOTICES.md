# Licensing and third-party notices

The [MIT license](LICENSE) covers original MikuDev work unless a file states
otherwise. Keep the copyright and license notices in the files you use.

## Source files in this repository

The board support and build configuration originate from
[imx-forge at 6bddf1a](https://github.com/Awesome-Embedded-Learning-Studio/imx-forge/tree/6bddf1a17ecc8c6be542fdc0f61a1cc8274d90bd).
The [upstream MIT notice](LICENSE.imx-forge) credits Awesome-Embedded-Learning-Studio.
Individual board files and patch contents carry additional notices.

| File | License and provenance |
| --- | --- |
| [Linux DTS](bsp/imx6ull/dts/imx6ull-aes.dts) | Freescale Semiconductor, Inc. (2016). GPL version 2 or MIT, at your option. |
| [Linux DTSI](bsp/imx6ull/dts/imx6ull-aes.dtsi) | Freescale Semiconductor, Inc. (2015). GPL version 2 only. MikuDev added the USDHC1 no-1-8-v property on 2026-12-13. |
| [U-Boot patch](bsp/imx6ull/uboot/uboot.patch) | From imx-forge, patches/uboot-mainline/charlies_board.patch. Retains Freescale and NXP notices. Follow each affected file's terms, including the headers in the patch and the underlying U-Boot files. |
| [Example kernel module](drivers/01_hello/hello.c) | MikuDev. GPL version 2 only or MIT, at your option. |
| [Example application](apps/01_hello/main.c) | MikuDev. MIT. |

The [GNU General Public License, version 2](LICENSES/GPL-2.0.txt) is included
in full. The original headers use GPL-2.0 for version 2 only and GPL-2.0+
for version 2 or any later version. An OR expression gives a choice for that
specific file. The DTS and its included DTSI have separate terms.

## Separately downloaded components

The [Git submodules](.gitmodules) use the Linux, U-Boot, Buildroot
and wireless-regdb revisions recorded in the parent repository. After fetching, see Linux COPYING and LICENSES/,
U-Boot Licenses/README, Buildroot COPYING and wireless-regdb LICENSE in
their respective source directories. Buildroot packages, including BusyBox,
carry their own license notices.

The image contains compiled software and embeds regulatory.db and its
signature in the kernel. Before distributing a binary release, review its
actual components and prepare the applicable notices and corresponding
source for the exact versions, patches, configuration and build scripts used.
