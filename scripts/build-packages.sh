#!/bin/bash
# Compiles the package sets in portage/sets. Finished packages are reused on the next run.
set -euo pipefail

enter=$(cd "$(dirname "$0")" && pwd)/enter.sh
toolchain=(sys-libs/glibc sys-devel/binutils sys-devel/gcc dev-lang/rust-bin)

if (($# == 0)); then
    set -- @novax-base @novax-gaming @novax-tools
fi

# Portage trusts its index of finished packages, which still lists deleted ones.
"$enter" emaint --fix binhost
"$enter" emerge --oneshot --usepkg "${toolchain[@]}"
# rust-bin only compiles rust; once rust is installed, every package uses that.
"$enter" emerge --oneshot --usepkg dev-lang/rust
"$enter" emerge --emptytree --usepkg --exclude "${toolchain[*]}" "$@"
