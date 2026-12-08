#!/usr/bin/env sh
set -e
MIRROR=https://github.com/weaveworks/eksctl/releases/download
APP=eksctl
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

# prints the checksum of an exactly named file, or nothing when it is not listed
lookup()
{
    awk -v f="$2" '$2 == f || $2 == "*" f {print $1}' "$1"
}

# dl <ver> <checksums file> <os> <arch> [archive type] [optional]
# a missing asset is fatal unless it is flagged optional
# (upstream stopped publishing armv6 and armv7 builds as of v0.215.0)
dl()
{
    local ver="$1"
    local lchecksums="$2"
    local os="$3"
    local arch="$4"
    local archive_type="${5:-tar.gz}"
    local optional="${6:-}"
    local platform="${os}_${arch}"
    local file="${APP}_${platform}.${archive_type}"
    local url="$MIRROR/$ver/$file"
    local sum

    sum=$(lookup "$lchecksums" "$file")
    if [ -z "$sum" ] && [ -n "$optional" ];
    then
        echo "$ver: no $file upstream; skipping" >&2
        return 0
    fi
    if ! printf '%s' "$sum" | grep -Eq '^[0-9a-f]{64}$';
    then
        echo "missing or bad sha256 for $url: '$sum'" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$sum"
}

dl_ver()
{
    local ver="$1"
    # https://github.com/weaveworks/eksctl/releases/download/v0.66.0/eksctl_checksums.txt
    local lchecksums="$DIR/${APP}_${ver}_checksums.txt"
    local rchecksums="$MIRROR/$ver/${APP}_checksums.txt"
    if ! curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "$rchecksums";
    then
        echo "failed to download $rchecksums" >&2
        exit 1
    fi

    printf "  # %s\n" "$rchecksums"
    printf "  %s:\n" "$ver"

    dl "$ver" "$lchecksums" Darwin amd64
    dl "$ver" "$lchecksums" Darwin arm64
    dl "$ver" "$lchecksums" Linux amd64
    dl "$ver" "$lchecksums" Linux armv6 tar.gz optional
    dl "$ver" "$lchecksums" Linux armv7 tar.gz optional
    dl "$ver" "$lchecksums" Linux arm64
    dl "$ver" "$lchecksums" Windows amd64 zip
    dl "$ver" "$lchecksums" Windows armv6 zip optional
    dl "$ver" "$lchecksums" Windows armv7 zip optional
    dl "$ver" "$lchecksums" Windows arm64 zip
}

for v in "${@:-v0.233.0}"
do
    dl_ver "$v"
done
