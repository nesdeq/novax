# novax: the fastest Linux gaming OS for the Retroid Pocket Nova

![Retroid Pocket Nova running novax: Steam's performance menu with frame generation and VRR switched on](docs/images/nova.png)

novax turns the Retroid Pocket Nova into a Steam handheld. It boots from an SD card straight into Steam's gaming mode and plays Windows, Linux and Android games. The Android on the internal storage never finds out.

Hands down the fastest image for this hardware, with the highest frame rate in every game. We are, of course, completely neutral.

| Made for exactly this | |
|---|---|
| Chip | Qualcomm QCS8550 (SM8550), the Snapdragon 8 Gen 2's IoT sibling |
| CPU | 1x Cortex-X3 at 2.96 GHz, 2x Cortex-A715 and 2x Cortex-A710 at 2.8 GHz, 3x Cortex-A510 at 2.0 GHz |
| GPU | Adreno 740 at 680 MHz |
| Display | 4.5 inch OLED, 1280x960, 120 Hz with variable refresh rate |

## Why it is fast

Other distributions support dozens of devices. novax supports one and is insufferable about it.

- **Everything compiled for this chip:** `-O3`, ARMv9 instructions, tuned for the Cortex-X3, and link-time optimization nearly everywhere, from the C library to the compositor. Proton is built for the same chip. Ready-made packages can't do that, which is the whole reason there is a Gentoo underneath.
- **A kernel on a diet:** Linux 7.4 starts from `allnoconfig` and gets only what the Nova uses. What is left is built with `-O3` and ThinLTO and runs at 1000 Hz with full preemption and the LAVD gaming scheduler.
- **Over 300 patches:** more than 160 for the kernel, the rest for Proton, Wine, FEX, Mesa, gamescope and friends.
- **EROFS and ext4:** a read-only system compressed with zstd, and ext4 for games. They won [Bootlin's SD card tests](https://bootlin.com/pub/conferences/2023/eoss/opdenacker-finding-best-block-filesystem/opdenacker-finding-best-block-filesystem.pdf), so we stopped arguing.
- **Configured for games:** they get the five large cores, Steam's menus get the GPU first, and swap is compressed RAM.
- **2x frame generation in any game:** 43 fps in, 87 fps out, for 0.75 ms of GPU time per frame (Battle Chasers: Nightwar, native resolution).

The receipts are in [docs/decisions.md](docs/decisions.md), the design in [docs/architecture.md](docs/architecture.md).

## What is inside

| Version 0.1.8 | |
|---|---|
| Kernel | Linux 7.4, scx_lavd 1.1.5 |
| Graphics | Mesa 26.3.2 (Turnip), gamescope 3.17.4, MangoHud 0.8.4 |
| Windows games | Proton Experimental 11.0 (2026-12-03) with Wine 11.0, DXVK 3.1.1, VKD3D-Proton 3.2.0 |
| x86 on ARM | FEX 2612.1 |
| System | systemd 261.2, glibc 2.43, PipeWire 1.6.12, BlueZ 5.87, InputPlumber 0.86.1 |
| Built with | GCC 16.2.1, Clang 23.1.6 |

## Install

There is no download, because the image contains Steam and vendor firmware, and lawyers don't do frame generation. [Build it](docs/build.md) on an Apple silicon Mac, M2 or later.

You need [OpenABL](https://github.com/OpenHandheldCollective/OpenABL) 1.2 or later on the device and an SD card of at least 32 GB.

1. Find the card with `diskutil list`. The next step overwrites the system on it, so look twice.
2. Write the image, with the card's number in place of `N`:

   ```
   diskutil unmountDisk /dev/diskN
   xz -dc novax-<version>.img.xz | sudo dd of=/dev/rdiskN bs=4m
   ```

3. Put the card in and switch the device on. The first start copies 2 GB of Steam and is the only slow one.

A newer image on the same card keeps games, settings and logins.

## Use

<img src="docs/images/menu.png" alt="Steam's performance menu on novax with power profile, frame generation and frame limit" width="300" align="right">

In Steam's performance menu:

- **Performance Profile:** Balanced, or Performance if you like the fan.
- **Frame Generation:** per game, in the advanced view. The frame limit and the overlay count generated frames too, so a limit of 60 is 30 from the game. Best for games that run at 30 to 55 fps.
- **Enable VRR:** on by default, in the advanced view.
- **Disable Frame Limit:** turns the limit slider into one for the refresh rate. 60 Hz is fixed, 120 Hz is variable again.

Everywhere else:

- **Windows games:** choose novax's Proton under Properties > Compatibility.
- **SSH and `sudo`:** `ssh deck@<IP address>`, password `deck`. Change it under Settings > Developer > Change User Password, preferably before your flatmates read this. root cannot log in.
- **USB drives:** Settings > Storage formats them. Drives with a file system are mounted when plugged in.
- **Python:** `uv python install 3.14`.

<br clear="right">

## FAQ

**Is it finished?** Yes. It is fast, stable and good for everyday use. The 0.1 in the version is the only modest thing about it.

**Is this SteamOS for the Retroid Pocket Nova?** No, but it starts the same gaming mode.

**Does it run on the Retroid Pocket 6 or the AYN Odin 2?** No. A closely related chip, but different everything else. Try [Armada](https://github.com/armada-os/armada) or [ROCKNIX](https://github.com/ROCKNIX/distribution).

## Credits and license

Built on the work of [Retroid](https://github.com/RetroidPocket/linux), [Armada](https://github.com/armada-os/armada), [pocknix](https://github.com/shuuri-labs/pocknix-os), [PortareOS](https://github.com/portare-ch/portareos), [NovaDeck](https://github.com/Nova-Deck/os-build) and [ROCKNIX](https://github.com/ROCKNIX/distribution), who did the hard parts first.

GPL-2.0-only, see [LICENSE](LICENSE). A patch is under the license of the project it changes. Steam, the vendor firmware and the game in the picture belong to their owners. Not affiliated with Retroid, Valve or Qualcomm, who have been very patient about it.
