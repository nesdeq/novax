#!/bin/bash
# fetch.sh DIR <LIST: downloads what is missing or outdated of a list of "sha256  url" lines and prints the path of every file.
set -euo pipefail

cd "$1"
while read -r sum url; do
    file=${url##*/}
    if ! sha256sum --check --status <<<"$sum  $file" 2>/dev/null; then
        size=0
        until curl --fail --silent --show-error --location --continue-at - --output "$file.part" "$url"; do
            last=$size
            size=$(stat -c %s "$file.part" 2>/dev/null || echo 0)
            # Resumes as long as every attempt brings new data.
            if ((size <= last)); then
                rm -f "$file.part"
                exit 1
            fi
        done
        mv "$file.part" "$file"
        sha256sum --check --quiet <<<"$sum  $file"
    fi
    echo "$PWD/$file"
done
