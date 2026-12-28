#!/bin/bash
# Finds the app's latest published release and checks its disk image: the checksum against the
# release's SHA256SUMS, and the record of where it was built against the release workflow and the
# commit of the release's tag. Runs nothing from the release. Needs APP_REPO and GH_TOKEN, and
# writes changed, version and sha256 to GITHUB_OUTPUT when the cask has to change.
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if ! tag=$(gh api "repos/$APP_REPO/releases/latest" --jq .tag_name 2>"$work/err"); then
  if grep -q "HTTP 404" "$work/err"; then
    echo "No published release yet."
    exit 0
  fi
  cat "$work/err"
  exit 1
fi
version="${tag#v}"
if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::Unexpected tag: $tag"
  exit 1
fi
commit=$(gh api "repos/$APP_REPO/commits/tags/$tag" --jq .sha)

dmg="ClaudeCodeToys_${version}_macos_universal.dmg"
gh release download "$tag" -R "$APP_REPO" -p "$dmg" -p SHA256SUMS -D "$work/release"
sha256=$(sha256sum "$work/release/$dmg" | cut -d' ' -f1)
if ! grep -Eq "^${sha256} [ *]${dmg//./\\.}$" "$work/release/SHA256SUMS"; then
  echo "::error::$dmg does not match the release's SHA256SUMS"
  exit 1
fi
gh attestation verify "$work/release/$dmg" --repo "$APP_REPO" \
  --signer-workflow "$APP_REPO/.github/workflows/release.yml" \
  --source-digest "$commit"

bash .github/write-cask.sh "$version" "$sha256"
if [ -z "$(git status --porcelain Casks)" ]; then
  echo "The cask already offers $version."
  exit 0
fi
{
  echo "changed=true"
  echo "version=$version"
  echo "sha256=$sha256"
} >> "$GITHUB_OUTPUT"
