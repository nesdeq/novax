# novax: the fastest Linux gaming OS for the Retroid Pocket Nova

![Retroid Pocket Nova running novax: Steam's performance menu with frame generation and VRR switched on](docs/images/nova.png)

novax turns the Retroid Pocket Nova into a Steam handheld. It boots from an SD card into Steam's gaming mode and runs Windows, Linux and Android games. Android stays on the internal storage in case you ever miss it.

It is the fastest image you can put on a Nova and gets the highest frame rate in every game. We're biased, but we also **built our own GPU-accelerated frame generation for the Adreno 740**, so we think we've earned it.

| Hardware | |
|---|---|
| Chip | Qualcomm QCS8550 (SM8550), the IoT version of the Snapdragon 8 Gen 2 |
| CPU | 1x Cortex-X3 at 2.96 GHz, 2x Cortex-A715 and 2x Cortex-A710 at 2.8 GHz, 3x Cortex-A510 at 2.0 GHz |
| GPU | Adreno 740 at 680 MHz |
| Display | 4.5 inch OLED, 1280x960, 120 Hz with variable refresh rate |

## We built our own damn frame generation

On Linux you usually buy Lossless Scaling and hook it into your games. We had an Adreno 740 with block matching hardware in its texture units, so we put that to work and wrote the whole thing ourselves. It lives in gamescope, works in any game at native resolution, and has a switch per game in Steam's performance menu.

| Battle Chasers: Nightwar, 1280x960 | |
|---|---|
| Rendered by the game | 43 fps |
| Shown on the screen | 87 fps |
| GPU time per generated frame | 0.80 ms |

For scale: all of our shaders together are smaller than the motion search in FSR's optical flow, and that is only one of its seven passes. [How it works and what we compared it with](https://gist.github.com/nesdeq/31eb4362ee3f67468cb0b17262172d5b)

## Why it is fast

Other distributions support dozens of devices. We support one and got a bit obsessive about it.

- **Compiler flags:** everything from the C library to the compositor is compiled with `-O3` and ARMv9 instructions, tuned for the Cortex-X3, and nearly all of it with link-time optimization. Proton is built for the same chip. This is why we use Gentoo: ready-made packages also have to run on somebody's old Raspberry Pi.
- **Kernel:** Linux 7.4 with only the drivers and options the Nova uses, built with `-O3` and ThinLTO. It runs at 1000 Hz with full preemption and the LAVD gaming scheduler.
- **Patches:** over 300. More than half are for the kernel, the rest for Proton, Wine, FEX, Mesa, gamescope and others.
- **File systems:** the system is a read-only EROFS image compressed with zstd, and games are on ext4. We picked both from [Bootlin's SD card tests](https://bootlin.com/pub/conferences/2023/eoss/opdenacker-finding-best-block-filesystem/opdenacker-finding-best-block-filesystem.pdf).
- **Configuration:** games run on the five large cores, Steam's menus have priority on the GPU, and swap is compressed RAM.

The whole design is in [docs/architecture.md](docs/architecture.md).

## Versions

| novax 0.1.18 | |
|---|---|
| Kernel | Linux 7.4, scx_lavd 1.1.5 |
| Graphics | Mesa 26.3.2 (Turnip), gamescope 3.17.4, MangoHud 0.8.4 |
| Windows games | Proton Experimental 11.0 (2026-12-03) with Wine 11.0, DXVK 3.1.1, VKD3D-Proton 3.2.0 |
| x86 on ARM | FEX 2612.1 |
| Streaming | Nightjar 8.3.1 |
| System | systemd 261.2, glibc 2.43, PipeWire 1.6.12, BlueZ 5.87, InputPlumber 0.86.1 |
| Compilers | GCC 16.2.1, Clang 23.1.6 |

## Install

You need [OpenABL](https://github.com/OpenHandheldCollective/OpenABL) 1.2 or later on the device and an SD card of at least 32 GB.

1. Download the image from the [latest release](../../releases/latest), or [build it yourself](docs/build.md).
2. Find the card with `diskutil list`. Check the number twice, the next step overwrites the system on that disk.
3. Write the image, with the card's number in place of `N`:

   ```
   diskutil unmountDisk /dev/diskN
   xz -dc novax-<version>.img.xz | sudo dd of=/dev/rdiskN bs=4m
   ```

4. Put the card in and switch the device on. The first start takes longer because it copies 2 GB of Steam.
5. Sign in and install your games. There's nothing to set up: they run with novax Proton, which is built for this chip and has fixes for crashes and hangs on ARM that Valve's doesn't.

Writing a newer image to the same card keeps your games, settings and logins.

## Use

<img src="docs/images/menu.png" alt="Steam's performance menu on novax with power profile, frame generation and frame limit" width="300" align="right">

In Steam's performance menu:

- **Performance Profile:** Balanced, or Performance if you don't mind hearing the fan.
- **Frame Generation:** per game, in the advanced view. The frame limit and the overlay include the generated frames, so a limit of 60 means 30 from the game. Works best in games that run at 30 to 55 fps.
- **Enable VRR:** on by default, in the advanced view.
- **Disable Frame Limit:** turns the limit slider into one for the refresh rate. 60 Hz is a fixed rate, 120 Hz is variable again.

Everything else:

- **Proton:** every x86 game uses novax Proton, even one with a Linux version, so Steam downloads the Windows version instead. Android games use Valve's Lepton, and ARM64 programs you add yourself run without either. A single game can get another version under Properties > Compatibility.
- **Shader pre-caching:** off, so no game makes you wait for "Processing Vulkan shaders". Something new on the screen may stutter the first time instead.
- **Streaming from your PC:** [Nightjar](https://github.com/RamazanKara/nightjar) is in your library from the second start on. It works with Rubylight, Sunshine, Apollo and other Moonlight hosts, and decodes on the Nova's video hardware. Remove it from the library if you don't need it, it won't come back.
- **SSH and `sudo`:** `ssh deck@<IP address>`, password `deck`. Please change it, under Settings > Developer > Change User Password. root cannot log in.
- **USB drives:** Settings > Storage formats them. Drives with a file system are mounted when plugged in.
- **Gyro:** off, because its sensors cost 6 % of a CPU core all the time, even when no game uses them. To aim by tilting, run `echo INPUTPLUMBER_FASTRPC=1 | sudo tee /etc/novax-gyro` and restart.
- **Python:** `uv python install 3.14`.

<br clear="right">

## FAQ

**Is it finished?** Yes. It's fast, it's stable and it's good for everyday use. We're just stingy with version numbers.

**Is this SteamOS for the Retroid Pocket Nova?** No, but it starts the same gaming mode.

**Does it run on the Retroid Pocket 6 or the AYN Odin 2?** No, only on the Nova. For those, try [Armada](https://github.com/armada-os/armada) or [ROCKNIX](https://github.com/ROCKNIX/distribution).

## Credits and license

novax uses patches and findings from [Retroid](https://github.com/RetroidPocket/linux), [Armada](https://github.com/armada-os/armada), [pocknix](https://github.com/shuuri-labs/pocknix-os), [PortareOS](https://github.com/portare-ch/portareos), [NovaDeck](https://github.com/Nova-Deck/os-build) and [ROCKNIX](https://github.com/ROCKNIX/distribution). Thank you, we owe you a beer each.

GPL-2.0-only, see [LICENSE](LICENSE). A patch is under the license of the project it changes. Steam, the vendor firmware and the game in the picture belong to their owners.
