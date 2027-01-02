# novax architecture

## What

A source-built Gentoo Linux for the Retroid Pocket Nova. It boots from an SD card straight into Steam's gaming mode and runs x86 and native games as smoothly, responsively and efficiently as the hardware allows.

| Item | Value |
|---|---|
| SoC | QCS8550 (SM8550): 1x Cortex-X3, 2x A715, 2x A710, 3x A510, Adreno 740 GPU |
| Panel | 1280x960 OLED, 60 Hz or variable from 65 to 120 Hz |
| Deliverable | `novax-<version>.img.xz`, flashed to an SD card |
| Goal, Performance profile | Highest frame rate and 1% lows that hold over a long session |
| Goal, Balanced profile | A steady target frame rate at the lowest power |
| Goal, both | All Nova hardware works |

Every package is compiled with the flags below, except these, which only exist as binaries or are used as shipped:

- Steam client (Valve's native ARM64 build)
- Vendor firmware: audio DSP, GPU, Wi-Fi, Bluetooth, video, speaker amplifiers
- FEX's x86 root filesystem
- Wine Mono, Wine Gecko and Xalia, which Proton contains
- OpenABL and the vendor boot chain, which are already on the device and stay unchanged

Out of scope: other devices, a desktop environment, an installer for internal storage.

## What limits games, and the answer to it

| Limit | Answer |
|---|---|
| CPU speed in x86 games | Own Proton build: it bundles FEX, Wine, DXVK and VKD3D, which system packages do not reach |
| GPU | Current Mesa (Turnip), tuned for the Adreno 740 |
| Heat | No permanent clock locks, early fan in Performance |
| Loading | Compressed read-only system, ext4 for games |
| Memory | Compressed swap in RAM |
| Uneven frame times | Variable refresh rate |
| Low frame rates | A generated frame between every two, switched per game |
| Input lag | gamescope directly on the display, LAVD, 120 Hz |
| Menus over a running game | Games submit to a lower GPU priority than Steam |
| Native games | ARM64 Linux games, emulators, Android games through Valve's Lepton |

## How

### Boot

```
vendor firmware > OpenABL (internal storage) > boot entry (SD card) > kernel > /usr/lib/novax/init > systemd > gamescope + Steam
```

- OpenABL 1.2 or later reads the boot entry from the SD card. If internal storage has one as well, that comes first. No U-Boot, GRUB or initramfs.
- The boot entry names the Nova device tree, so OpenABL's *Device model* setting is not needed.
- SD, UFS, EROFS, ext4 and display drivers are built into the kernel. The DSP loader is a module, because it needs firmware from the root filesystem.
- `/usr/lib/novax/init` runs before systemd: it creates the data partition on the first start, checks and mounts it, and puts `/boot`, `/var` and the changes to `/etc` in place.

```
title      novax <version>
version    <version>
sort-key   novax
linux      /novax/<version>/Image
devicetree /novax/<version>/qcs8550-retroidpocket-rpnova.dtb
options    root=PARTUUID=<uuid> rootfstype=erofs rootwait ro init=/usr/lib/novax/init quiet ...
```

`scripts/build-image.sh` holds the complete list of kernel arguments.

### Image

| Number | Partition | Format | Contents |
|---|---|---|---|
| 1 | `novax-boot` | FAT32 | Kernel, device tree and boot entry |
| 2 | `novax-system-a` | EROFS | Read-only system |
| 3 | `novax-system-b` | none | Reserved for the update in step 8 |
| 4 | `novax-data` | ext4 with case-insensitive folders | `/home`, `/var` and changes to `/etc` |

The image contains partitions 1 and 2. The first start creates 3 and 4 and fills the card. Writing a new image to the card keeps the data partition.

The system finds its partitions by name on the disk it started from, so the same four also work behind the vendor's on internal storage. It creates partitions only on a card with a new image.

Steam runs as the user `deck` with the default password `deck`, which works for SSH and `sudo` from the first start. root cannot log in. Steam's developer mode is on by default, because Steam changes the password there.

Steam calls programs named `steamos-*` for what a SteamOS device does outside of Steam, such as setting the password, formatting a USB drive or card, or a factory reset. `system/usr/bin` holds this system's versions. A factory reset gives the data partition another label, and the next start formats it.

EROFS was the fastest read-only filesystem and ext4 the best all-round writable one in [Bootlin's SD card tests](https://bootlin.com/pub/conferences/2023/eoss/opdenacker-finding-best-block-filesystem/opdenacker-finding-best-block-filesystem.pdf). Case-insensitive folders serve Windows games.

### Updates

An update is a newer image written to the card. It replaces the boot entry and system A, so the way back is to write the older image.

Step 8 replaces this with an update on the device that rolls back: it writes the unused system partition and adds a boot entry with a limited number of attempts (`novax-<version>+3.conf`), which OpenABL counts down. A service removes the counter when Steam's gaming mode is up. When no attempts are left, OpenABL starts the previous version.

### Build

```
arm64 VM > Gentoo build root > binary packages > clean target root > image
```

- The build runs natively on arm64 in the VM defined by `vm/builder.yaml`. Nothing is compiled on the Nova.
- The target root is assembled only from our binary packages, so no build tools or stage3 binaries end up in the image.
- All inputs are pinned by version and checksum: stage3, Gentoo tree, overlays, kernel, patches, firmware.

### Compiler flags

```
-O3 -pipe -march=armv9-a+aes+sha2+sha3+i8mm+bf16+nosve -mtune=cortex-x3
-flto -fno-semantic-interposition
-Werror=odr -Werror=lto-type-mismatch -Werror=strict-aliasing
```

| Choice | Reason |
|---|---|
| `+nosve` | Build steps run freshly compiled programs, and the build host cannot execute SVE |
| `+aes+sha2` instead of `+crypto` | Clang's `+crypto` also enables SM4, which the build host lacks |
| `-Werror=` group | Turns code that is unsafe under LTO into a build failure instead of a runtime bug |
| No `-Ofast`, `-ffast-math` | They break correct floating-point results |
| No `-funroll-loops` | Larger code, often slower |

GCC builds userspace. Clang builds the kernel and what requires it, such as FEX. Rust packages use the same CPU features with LTO.

**Exceptions:** flag filters in Gentoo's ebuilds stay. If a package still fails to build or fails its tests, only the flag at fault is removed, for that package only, and the evidence is recorded next to the entry. Mesa starts without LTO because upstream does not support it.

### Kernel

Linux 7.4 from kernel.org with the Nova's drivers ported onto it. Retroid built the device, so its sources come first and win every conflict:

| Order | Source | Used for |
|---|---|---|
| 1 | Retroid `linux`, branch `retroidpocket/v7.3` | Device tree, panel, display pipeline, gamepad, stick LEDs, touch, fan, audio and microphone routing, Wi-Fi recovery |
| 2 | Retroid `alsa-ucm-conf` and `audioreach-topology` | Speaker, headphone, microphone and DisplayPort audio configuration |
| 3 | Armada, then pocknix-os | Only what Retroid lacks: rumble, gyro, suspend and power fixes, GPU fixes, FEX support, firmware files |
| 4 | PortareOS | Variable refresh rate and the panel's video mode, measured on a Nova |
| 5 | NovaDeck | Fixes for GPU clocks, Wi-Fi and video decoding |
| 6 | kernel.org | Fixes that came after 7.4 |

- **Device tree:** Retroid's. The one in 7.4 is older and lacks the panel, gamepad, stick LEDs and internal microphones. Its low-power modes for voltage regulators are a tuning candidate.
- **Patches:** `kernel/patches/series` lists each one with its source and reason. A patch is dropped once upstream contains it.
- **Panel:** runs in DSI video mode, because the display hardware can only wait for a late frame there. Below 65 fps a timer in the driver shows each frame twice or more. The panel starts at brightness 0 and gets the user's value once it is on.
- **Firmware:** files use the names in Retroid's device tree. The gyro's sensor data is pinned together with the audio DSP firmware it was captured with.
- **Configuration:** `kernel/config` lists what the Nova uses, and everything it does not list is off (`allnoconfig`). `sched_ext`, BTF, ftrace, debugfs and the energy model stay, because `scx_lavd` needs them. Binder stays for Android games.
- **Page size:** 4K, because x86 programs need it.
- **Optimization:** Clang ThinLTO, `-O3` and `-mtune=cortex-x3`.

### Power profiles

Two profiles, switched in Steam's performance menu through steamos-manager. It applies the CPU limits and starts `novax-profile@<name>`, which sets the rest and reads every value back. Balanced is the default.

| Setting | Balanced | Performance |
|---|---|---|
| CPU scheduler | `scx_lavd --balanced` | `scx_lavd --performance` |
| CPU governor | `schedutil`, up to 2016, 2323 and 2477 MHz (small, large and prime cores) | `schedutil`, full range: 2016, 2803 and 2957 MHz |
| GPU governor | `simple_ondemand`, 220 to 680 MHz, load checked every 50 ms | `simple_ondemand`, 220 to 680 MHz, load checked every 16 ms |
| Fan | Retroid's temperature points | Same levels 10 °C earlier |
| Wi-Fi power save | on | off |

- Clocks are never locked to the maximum: a locked CPU takes heat budget from the GPU and the reverse.
- These are start values. Step 7 sets the final ones from measurements on the Nova.
- The kernel controls the fan from CPU and GPU temperature. A profile only moves the temperature points.
- The frame rate limit is set per game in Steam, which offers it for both profiles.
- Same in both: interrupts on cores 0 to 2, zram with zstd, realtime priority for display and audio threads (the kernel's default for interrupt threads, `--rt` for gamescope, rtkit for PipeWire).
- Left alone in both: the `schedutil` rate limit, because LAVD sets the CPU frequency targets, and PCIe power saving, because only Wi-Fi uses PCIe and has its own setting.
- The kernel's thermal limits stay active in both, and nothing is overclocked.
- UPower switches the device off at 3 % battery in both.

### Gaming stack

Mesa (Turnip Vulkan, Freedreno OpenGL), gamescope, PipeWire, InputPlumber, MangoHud, steamos-manager, scx, FEX, Steam ARM64, Proton, Lepton, systemd.

- systemd starts gamescope with Steam in gaming mode (Big Picture) at boot. This is the only graphical session: no desktop environment and no display manager is installed.
- A bar on the text console covers the seconds until Steam has a window. gamescope leaves the console running until its first picture. Then every start plays the movie that Valve shows only at the first one. It is entered as the chosen startup movie in Steam's own settings, where another one can be picked.
- Our Proton build runs every x86 game, also one with a Linux version. `steam-preload` makes it Steam's default with a priority above Valve's choices for single games. Another version can be chosen per game. Android games, the ARM64 versions of Factorio and RimWorld, and ARM64 programs from outside of Steam run without it. Steam installs the runtime from Valve that it needs with the first game.
- Steam's shader pre-caching is off. Steam's start script enters `DisableShaderCache` into `config.vdf` unless it is already there, because gaming mode has no switch for it. Turnip and DXVK compile shaders while a game loads them. Valve's converted videos come with the same downloads, and our Proton plays H.264, VP9, WMV and VC-1 without them.
- The gamepad reports its buttons by position. `steam-preload` tells Steam that they carry Nintendo's letters, so the right button selects and Steam shows the printed letters.
- The motion sensors are off. `/etc/novax-gyro` with `INPUTPLUMBER_FASTRPC=1` in it turns them on: InputPlumber reads them, and `novax-sensors` serves the audio DSP the files it needs for that.
- Variable refresh is Steam's own switch in the performance menu. The prepared Steam configuration turns it on. Steam's refresh rate slider at 60 Hz pauses it for a fixed rate.
- Frame generation is a switch next to it, per game. gamescope searches the motion between two finished frames with the GPU's block matching, draws the one between them and shows the game's own half a frame time later. The frame limit and the overlay count both. `steam-preload` adds the switch to Steam's interface in memory.
- The session writes `FD_LOW_PRIORITY=1` to a file that Steam's launcher passes to games. Our Mesa then puts their work on a GPU ring that Steam's menus preempt.
- Steam moves the mouse through X11. Xwayland forwards that to gamescope with libei.
- Nightjar streams games from a PC. Steam's start script enters it once into each account's list of programs from outside of Steam, before the client reads that list, and puts its pictures next to it. Nothing in Steam is changed for it, so it does not depend on the version of the client. FFmpeg is built with only the three decoders it uses, on top of the same VA-API driver as Steam's own streaming.
- `uv` installs Python versions into the user's home directory. The image has no Python of its own.
- SDL 2, SDL 3 and PulseAudio's client library are installed for native games from outside of Steam. SDL 2 is the version that runs on SDL 3.
- Android games run in Lepton, which Steam installs. The system adds what Lepton expects from it:
  - Mesa and Fossilize for Android, built by the package `lepton-guest`
  - Steam's virtual controllers, passed into the container by Podman's own configuration
  - Android settings under `/usr/share/guestos/android`. They also turn off Android's adb server, which would accept connections from the network without a key.

## Steps and gates

Steps run in this order. A step starts only when the previous gate has passed. A failure is fixed in the step that caused it, and every gate from that step on is run again. Steps 1 to 5 run on the build host, 6 to 8 need the Nova.

### 1. Build host

Create the VM and unpack the Gentoo stage3.

**Gate**
- [ ] The stage3 signature and checksum verify
- [ ] The VM reports every CPU feature named in the flags
- [ ] A test program built with the full flags runs correctly in the VM

### 2. Kernel

Port the drivers to Linux 7.4, write the configuration, collect the firmware.

**Gate**
- [ ] Kernel, modules and device tree compile, and the port adds no new warnings
- [ ] Every device in Retroid's device tree has its driver enabled
- [ ] Every firmware file named in the device tree is present with its checksum
- [ ] Every patch is listed with its source commit and reason

### 3. System

Rebuild the toolchain with the target flags, then every package, and assemble the target root.

**Gate**
- [ ] No failed packages, and none taken from an external binary host
- [ ] Every package records the target flags or is listed as an exception with evidence

### 4. Gaming stack

Build graphics, audio, input, FEX, Proton, the gaming session, `scx_lavd` and the power profiles.

**Gate**
- [ ] No desktop environment, display manager or second session is installed
- [ ] An x86 test program runs through FEX, and a Windows test program through Proton
- [ ] Both profiles name every performance control or record why one stays unchanged

### 5. Image

Assemble, compress and check the image.

**Gate**, tested by `scripts/check-image.sh`
- [ ] The system partition mounts, and its services start in a container without failures that are not caused by missing Nova hardware
- [ ] Boot entry, kernel, device tree and partition IDs match
- [ ] The first start creates system B and a data partition that fills a larger disk, and a reflash keeps the data
- [ ] A start from internal storage uses our partitions there and changes none of the vendor's
- [ ] The image contains no keys, Steam logins or build-machine details
- [ ] `deck` can log in over SSH and use `sudo` with the default password, Steam can change it, and root cannot log in
- [ ] The device tree names every input device that InputPlumber waits for

### 6. First boot on the Nova

**Gate**
- [ ] The device boots straight into Steam's gaming mode without a keyboard
- [ ] Display at 120 and 60 Hz, brightness, touch, no white flash at start and wake
- [ ] Variable refresh follows the frame rate of a game, Steam's switch turns it off and on, and the refresh rate slider holds 60 Hz and brings it back at 120
- [ ] Frame generation doubles the frame rate of a game that has GPU time left, its switch keeps a value per game, the frame limit holds the doubled rate, the overlay shows it, and the log shows even frame times and no late frames
- [ ] Buttons including the two on the back, sticks, triggers, rumble, stick LEDs, and the gyro with `/etc/novax-gyro`
- [ ] Speakers, headphones, internal and headset microphone
- [ ] Wi-Fi with full throughput with power saving on and off, Bluetooth, USB, DisplayPort picture and sound
- [ ] GPU acceleration on Turnip and hardware video decoding
- [ ] Charging, battery level, fan, suspend and resume
- [ ] Memory bandwidth and power rails drop when idle: `dmesg` names the devices without a driver as forced to `sync_state()`, and `/sys/kernel/debug/interconnect/interconnect_summary` follows the load
- [ ] `scx_lavd` is active, and both profiles read back correctly after boot, resume and a switch in Steam
- [ ] A Windows, a native ARM64 and an Android game start and play with sound and controls
- [ ] While an Android game runs, port 5555 is closed to the network
- [ ] A game that has a Linux version starts with our Proton without any setting, and a shortcut to an ARM64 program without it
- [ ] Internal storage is unchanged after a start from the card

### 7. Tuning on the Nova

Compare novax builds with each other in fixed game scenes. Change one thing at a time, and measure once the temperature is steady. Candidates:

- Profile values, including a raised CPU and GPU minimum, GPU governor thresholds and realtime priorities
- `scx_lavd` options and memory page sizes
- Mesa LTO, Armada's Mesa patches that keep mutable images compressed (UBWC), PGO with profiles recorded on the Nova
- SD card read-ahead and EROFS cluster size
- Regulator low-power modes, and the lowest CPU frequency during suspend

**Gate, for each change**
- [ ] It improves at least one metric by more than the run-to-run spread, and worsens none by more than that
- [ ] The step 6 gate still passes; otherwise the change is reverted

### 8. Release

Build the update on the device, then rebuild everything from a clean state.

**Gate**
- [ ] The image is built only from pinned inputs, starting from an empty build root
- [ ] An update from the previous image works, and a broken update rolls back by itself
- [ ] The release page has the complete image and its checksum, and the tag names the commit in the image's `BUILD_ID`
