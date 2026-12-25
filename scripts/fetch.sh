#!/bin/bash
# fetch.sh DIR <LIST: downloads what is missing of a list of "sha256  url" lines and checks every file.
set -euo pipefail

cd "$1"
while read -r sum url; do
    file=${url##*/}
    if [[ ! -e $file ]]; then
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
    fi
    echo "$sum  $file" | sha256sum --check --quiet
done
