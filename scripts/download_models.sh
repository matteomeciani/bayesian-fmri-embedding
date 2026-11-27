#!/usr/bin/env bash
set -euo pipefail
repo="${1:?Usage: bash scripts/download_models.sh OWNER/REPO}"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/release-assets"
mkdir -p "$out"
tmp=$(mktemp -d "$out/.download.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
gh release download v1.0.0 --repo "$repo" --pattern dcm-posteriors.npz --dir "$tmp"
(cd "$tmp" && shasum -a 256 -c "$root/results/posteriors.sha256")
mv "$tmp/dcm-posteriors.npz" "$out/dcm-posteriors.npz"
