# novax

A Gentoo Linux for the Retroid Pocket Nova, compiled for its CPU. It boots from an SD card straight into Steam's gaming mode.

## Install

Requires [OpenABL](https://github.com/OpenHandheldCollective/OpenABL) 1.2 or later on the device. Android on the internal storage stays unchanged.

1. Find the SD card with `diskutil list`. The next step overwrites the system on it.
2. Write the image, with the card's number in place of `N`:

   ```
   diskutil unmountDisk /dev/diskN
   xz -dc novax-<version>.img.xz | sudo dd of=/dev/rdiskN bs=4m
   ```

3. Put the card into the device and switch it on. The first start creates the data partition and copies 2 GB of Steam to it, so it takes longer than later ones.

Writing a newer image to the same card keeps games, settings and logins.

## Use

- **Power profiles:** Balanced and Performance, in Steam's performance menu.
- **Windows games:** novax's Proton is listed under Properties > Compatibility of a game.
- **Password:** in Steam, turn on Settings > System > Enable Developer Mode, then use Settings > Developer > Set User Password. There is none until then.
- **SSH and `sudo`:** `ssh deck@<IP address>` with that password, or with a key after `ssh-copy-id deck@<IP address>`. `sudo` asks for the same password. root cannot log in.
- **USB drives:** Settings > Storage formats them. A drive with a file system is mounted when it is plugged in.

## Build

See [docs/build.md](docs/build.md). The design is in [docs/architecture.md](docs/architecture.md).

## License

GPL-2.0-only, see [LICENSE](LICENSE). A patch is under the license of the project it changes. The image also contains Steam and vendor firmware, which have their own terms.
