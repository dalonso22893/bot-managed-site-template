#!/usr/bin/env bash
# Download a pinned actionlint release and verify its published checksum.
set -euo pipefail

version="${ACTIONLINT_VERSION:-1.7.12}"
version="${version#v}"
dest="${1:-.tools}"

arch="$(uname -m)"
case "$arch" in
  x86_64) arch="amd64" ;;
  aarch64|arm64) arch="arm64" ;;
  *)
    echo "::error::Unsupported architecture: ${arch}"
    exit 1
    ;;
esac

os="$(uname -s | tr '[:upper:]' '[:lower:]')"
asset="actionlint_${version}_${os}_${arch}"
base="https://github.com/rhysd/actionlint/releases/download/v${version}"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

curl --fail --silent --show-error --location --output "${tmpdir}/${asset}.tar.gz" \
  "${base}/${asset}.tar.gz"
curl --fail --silent --show-error --location --output "${tmpdir}/checksums.txt" \
  "${base}/actionlint_${version}_checksums.txt"

(
  cd "$tmpdir"
  grep " ${asset}.tar.gz$" checksums.txt | sha256sum --check --strict -
)
tar --extract --gzip --file "${tmpdir}/${asset}.tar.gz" --directory "$tmpdir" actionlint

mkdir -p "$dest"
install -m 755 "${tmpdir}/actionlint" "${dest}/actionlint"
printf '%s\n' "Installed actionlint ${version} to ${dest}/actionlint"
