#!/bin/bash
# Finds the app's latest published release and checks its disk image: the checksum against the
# release's SHA256SUMS, and its build attestation against the app's release workflow and the ref and
# commit of the release's tag. Runs nothing from the release. Needs APP_REPO and GH_TOKEN, and
# writes changed, version and sha256 to GITHUB_OUTPUT when the cask has to change.
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if ! tag=$(gh api "repos/$APP_REPO/releases/latest" --jq .tag_name 2>"$work/err"); then
  # With a cask there has been a release, so finding none now is a fault.
  if grep -q "HTTP 404" "$work/err" && [ ! -f Casks/claudecodetoys.rb ]; then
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
# The attestation must come from the release workflow of the app, on a GitHub runner, building the
# tag's commit. A release started by pushing the tag records the tag as its ref; one started by hand
# runs on main, before publishing creates the tag. --cert-identity is an exact match of the workflow
# and its ref (--signer-workflow is a pattern).
verified=
for ref in "refs/tags/$tag" refs/heads/main; do
  echo "Verifying the attestation as built from $ref"
  if gh attestation verify "$work/release/$dmg" --repo "$APP_REPO" \
    --cert-identity "https://github.com/$APP_REPO/.github/workflows/release.yml@$ref" \
    --source-ref "$ref" \
    --source-digest "$commit" \
    --signer-digest "$commit" \
    --deny-self-hosted-runners; then
    verified=true
    break
  fi
done
if [ -z "$verified" ]; then
  echo "::error::$dmg has no attestation from the release workflow for $tag ($commit)"
  exit 1
fi

bash .github/write-cask.sh "$version" "$sha256"
# Assigned first: a failing git inside the test itself would pass as "nothing changed".
status=$(git status --porcelain Casks)
if [ -z "$status" ]; then
  echo "The cask already offers $version."
  exit 0
fi
{
  echo "changed=true"
  echo "version=$version"
  echo "sha256=$sha256"
} >> "$GITHUB_OUTPUT"
