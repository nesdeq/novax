# novax

A Gentoo Linux for the Retroid Pocket Nova, compiled for its CPU. It boots from an SD card straight into Steam's gaming mode.

## Install

Requires [OpenABL](https://github.com/OpenHandheldCollective/OpenABL) 1.2 or later on the device and an SD card of at least 32 GB. Android on the internal storage stays unchanged.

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
- **Variable refresh rate:** on by default. The switch is in the same menu, in the advanced view.
- **Fixed 60 Hz:** "Disable Frame Limit" turns the slider for the frame limit into one for the refresh rate. 120 Hz brings the variable refresh rate back.
- **Frame generation:** shows a calculated frame between every two of a game. The switch is in the same view and counts per game. The frame limit and the overlay count both kinds, so a limit of 60 is 30 from the game. It adds a little more than half a frame of delay and holds a game at 60 fps of its own.
- **Windows games:** novax's Proton is listed under Properties > Compatibility of a game.
- **SSH and `sudo`:** `ssh deck@<IP address>`, password `deck`. Change it in Steam under Settings > Developer > Change User Password. root cannot log in.
- **Python:** `uv python install 3.14` installs a version into your home directory.
- **USB drives:** Settings > Storage formats them. A drive with a file system is mounted when it is plugged in.

## Build

See [docs/build.md](docs/build.md). The design is in [docs/architecture.md](docs/architecture.md), the reasons for it in [docs/decisions.md](docs/decisions.md).

## License

GPL-2.0-only, see [LICENSE](LICENSE). A patch is under the license of the project it changes. The image also contains Steam and vendor firmware, which have their own terms.
