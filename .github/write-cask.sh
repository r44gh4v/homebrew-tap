#!/bin/bash
# Writes Casks/claudecodetoys.rb from the template: write-cask.sh <version> <sha256>
set -euo pipefail

version="${1:-}"
sha256="${2:-}"
if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::Not the version of a release: $version"
  exit 1
fi
if ! [[ "$sha256" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Not a SHA-256 checksum: $sha256"
  exit 1
fi

mkdir -p Casks
sed -e "s|__VERSION__|$version|" -e "s|__SHA256__|$sha256|" \
  .github/claudecodetoys.rb.template > Casks/claudecodetoys.rb
