# Build

## Requirements

- An Apple silicon Mac whose CPU has `bf16` and `i8mm` (M2 or later)
- [Lima](https://lima-vm.io) 2
- 12 GiB of RAM and 100 GiB of disk space for the VM

## Create the VM

```
limactl start --name novax-builder --mount-only "$PWD" vm/builder.yaml
limactl restart novax-builder
```

The restart activates the kernel that the first start installed. The VM sees this directory read-only and keeps everything it produces under `/srv/novax`.

## Build the image

The image takes its timestamps from the last commit, so commit changes first. Run the scripts in this order, each with

```
limactl shell --workdir / novax-builder -- sudo "$PWD/scripts/<script>"
```

| Script | Result |
|---|---|
| `build-root.sh` | Gentoo build root with the pinned stage3 and package tree |
| `build-packages.sh` | Binary packages of all sets in `portage/sets` |
| `build-kernel.sh` | Kernel, modules and device tree |
| `build-steam.sh` | Steam client, as its own updater installs it |
| `build-proton.sh` | Proton with the patches in `proton/patches` |
| `build-image.sh <version>` | `/srv/novax/novax-<version>.img.xz` and its checksum |
| `check-image.sh <version>` | First start, reflash and services of the image, tested on a virtual card, and a start from virtual internal storage |

Copy the image out of the VM:

```
limactl copy "novax-builder:/srv/novax/novax-<version>.img.xz*" .
```

`enter.sh [command]` runs a command or a shell in the build root.

## Change something

| Change | Do this |
|---|---|
| Files of the running system | Edit `system/`, run `build-image.sh` |
| Installed packages | Edit `portage/sets`, run `build-packages.sh` |
| Patches in `portage/patches`, files in `overlay/`, compiler flags | Delete the package's files in `/srv/novax/root/var/cache/binpkgs`, run `build-packages.sh` |
| Kernel options or patches | Edit `kernel/config` or `kernel/patches/series`, run `build-kernel.sh` |
| Pinned downloads | Edit `sources.lock` (checksum, two spaces, address) and run the script that uses the file: `build-kernel.sh` (Linux), `build-steam.sh` (Steam's runtime), `build-proton.sh` (Gecko, Mono, Xalia). For stage3 and the package tree, restart the VM, delete `/srv/novax/root` and run every script |

Every change ends with `build-image.sh` and `check-image.sh`.
