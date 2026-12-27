#!/bin/bash
# Run on a macOS runner after Homebrew/actions/setup-homebrew (which taps and trusts this repository).
set -euo pipefail

cask="r44gh4v/tap/claudecodetoys"
app="/Applications/ClaudeCodeToys.app"

brew style r44gh4v/tap
# No --new: it runs the Gatekeeper and fame checks, which a third-party, unnotarised app fails.
brew audit --cask --strict --online "$cask"
brew livecheck --cask "$cask"

brew install --cask "$cask"
codesign --verify --deep --strict "$app"
lipo "$app/Contents/MacOS/ClaudeCodeToys" -verify_arch arm64 x86_64
xattr -p com.apple.quarantine "$app"

# Throwaway runner only: lift quarantine so the app can start and write its files,
# then list them to compare with the zap stanza. Information, not a pass or fail.
xattr -dr com.apple.quarantine "$app"
open "$app" || true
sleep 20
# Ask it to quit, so macOS writes its preferences; then make sure it is gone.
osascript -e 'tell application id "io.github.r44gh4v.claudecodetoys" to quit' || true
sleep 5
pkill -x ClaudeCodeToys || true
brew generate-zap "$cask" || true

brew uninstall --zap --cask "$cask"
test ! -e "$app"
