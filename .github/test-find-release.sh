#!/bin/bash
# Runs find-release.sh against a stand-in for gh, in a copy of this repository: no release or
# network is needed. Needs bash, git and coreutils.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"

cat > "$work/bin/gh" <<'GH'
#!/bin/bash
# The release the tests describe with FAKE_* variables.
case "$1 $2" in
  "api repos/app/repo/releases/latest")
    if [ -n "${FAKE_HTTP:-}" ]; then echo "gh: Error (HTTP $FAKE_HTTP)" >&2; exit 1; fi
    echo "${FAKE_TAG:-v1.2.3}" ;;
  "api repos/app/repo/commits/tags/v1.2.3")
    echo 0123456789012345678901234567890123456789 ;;
  "release download")
    out="${*: -1}"
    mkdir -p "$out"
    name=ClaudeCodeToys_1.2.3_macos_universal.dmg
    echo image > "$out/$name"
    sum=$(sha256sum "$out/$name" | cut -d' ' -f1)
    echo "${FAKE_SUM:-$sum}  $name" > "$out/SHA256SUMS" ;;
  "attestation verify")
    shift 3
    echo "$*" >> "$FAKE_LOG"
    [[ " $* " == *" --source-ref ${FAKE_BUILT_FROM:-refs/tags/v1.2.3} "* ]] ;;
  *)
    echo "unexpected: gh $*" >&2
    exit 1 ;;
esac
GH
chmod +x "$work/bin/gh"

failed=0
# check <name> <expected exit: ok|fail> <expected text> [VARIABLE=value...]
check() {
  local name="$1" expected="$2" text="$3" code=ok
  shift 3
  rm -rf "$work/repo" "$work/output" "$work/log"
  mkdir -p "$work/repo/.github"
  cp "$here/find-release.sh" "$here/write-cask.sh" "$here/claudecodetoys.rb.template" "$work/repo/.github/"
  git -C "$work/repo" init -q
  if [ -n "${before:-}" ]; then (cd "$work/repo" && eval "$before"); fi
  : > "$work/output"
  : > "$work/log"
  (cd "$work/repo" && env PATH="$work/bin:$PATH" APP_REPO=app/repo GITHUB_OUTPUT="$work/output" \
    FAKE_LOG="$work/log" "$@" bash .github/find-release.sh) > "$work/said" 2>&1 || code=fail
  if [ "$code" = "$expected" ] && grep -qF -e "$text" "$work/said" "$work/output" &&
    { [ "$code" = ok ] || [ ! -s "$work/output" ]; }; then
    echo "pass: $name"
  else
    echo "FAIL: $name"
    cat "$work/said" "$work/output"
    failed=1
  fi
}

# Every option the verification must carry, for the ref it was accepted with.
asked() {
  local ref="$1" commit=0123456789012345678901234567890123456789
  local want="--repo app/repo --cert-identity https://github.com/app/repo/.github/workflows/release.yml@$ref"
  want+=" --source-ref $ref --source-digest $commit --signer-digest $commit --deny-self-hosted-runners"
  if [ "$(tail -n 1 "$work/log")" != "$want" ]; then
    echo "FAIL: gh was asked: $(tail -n 1 "$work/log")"
    failed=1
  fi
}

check "a release started by its tag" ok "changed=true"
asked refs/tags/v1.2.3
check "a release started by hand on main" ok "changed=true" FAKE_BUILT_FROM=refs/heads/main
asked refs/heads/main
check "built from another branch" fail "has no attestation" FAKE_BUILT_FROM=refs/heads/other
check "built from another tag" fail "has no attestation" FAKE_BUILT_FROM=refs/tags/v1.2.2
check "a checksum that does not match" fail "does not match" FAKE_SUM="$(printf '0%.0s' {1..64})"
check "a tag that is no version" fail "Unexpected tag" FAKE_TAG='v1.2.3-rc.1'
check "no release yet" ok "No published release yet" FAKE_HTTP=404
check "GitHub failing" fail "HTTP 500" FAKE_HTTP=500
before='mkdir Casks && touch Casks/claudecodetoys.rb' \
  check "no release although there is a cask" fail "HTTP 404" FAKE_HTTP=404
# shellcheck disable=SC2016 # expanded later, by eval in the copy
before='bash .github/write-cask.sh 1.2.3 "$(echo image | sha256sum | cut -d" " -f1)" && git add Casks &&
  git -c user.name=t -c user.email=t@localhost commit -qm cask' \
  check "a cask that is already current" ok "already offers 1.2.3"
before='echo broken > .git/index' check "git failing" fail "index"

exit "$failed"
