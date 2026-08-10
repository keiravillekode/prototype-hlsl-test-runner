#!/usr/bin/env bash

# Synopsis:
# Unpack Mesa's lavapipe -- a CPU implementation of Vulkan -- into vendor/,
# without installing anything system-wide.
#
# Useful when you cannot install packages, when you have no GPU, or when you
# want to reproduce exactly what CI and the website run. `sudo apt-get install
# mesa-vulkan-drivers` does the same job more simply if you have root.
#
# The Vulkan loader is pointed at the unpacked driver through an ICD manifest
# rewritten to use an absolute path; nothing outside this repository is touched.

# Example:
# ./bin/fetch-lavapipe.sh
# ./bin/dev-setup.sh        # picks the driver up
# source bin/dev-env.sh

set -euo pipefail

die() { echo "$*" >&2; exit 1; }

command -v apt-get >/dev/null 2>&1 ||
    die "This script only knows how to fetch Debian and Ubuntu's mesa-vulkan-drivers package."
command -v dpkg >/dev/null 2>&1 || die "dpkg is required but not installed."
command -v jq >/dev/null 2>&1 || die "jq is required but not installed."

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
vendor_dir="${repo_root}/vendor"

echo "==> downloading mesa-vulkan-drivers"
tmp_dir=$(mktemp -d)
trap 'rm -rf "${tmp_dir}"' EXIT
(cd "${tmp_dir}" && apt-get download mesa-vulkan-drivers)

deb=$(find "${tmp_dir}" -maxdepth 1 -name '*.deb' | head -1)
[[ -n "${deb}" ]] || die "apt-get download produced no .deb"

rm -rf "${vendor_dir}/lavapipe"
mkdir -p "${vendor_dir}/lavapipe"
dpkg -x "${deb}" "${vendor_dir}/lavapipe"

# The packaged manifest names the driver library relatively, which only resolves
# for a system-wide install. Rewrite it to point at the copy just unpacked.
icd=$(find "${vendor_dir}/lavapipe" -name 'lvp_icd*.json' | head -1)
lib=$(find "${vendor_dir}/lavapipe" -name 'libvulkan_lvp.so' | head -1)
[[ -n "${icd}" && -n "${lib}" ]] || die "unexpected package layout: no lavapipe ICD or library"

jq --arg lib "$(realpath "${lib}")" '.ICD.library_path = $lib' "${icd}" \
    > "${vendor_dir}/lavapipe/lvp_icd.abs.json"

echo "==> unpacked to vendor/lavapipe"
echo "    re-run ./bin/dev-setup.sh to pick it up"
