# Homebrew tap for ClaudeCodeToys

[ClaudeCodeToys](https://github.com/r44gh4v/ClaudeCodeToys) is an independent desktop toolbox for Claude Code.
It is not made or endorsed by Anthropic.

The cask appears here with the first release.

## Install

```sh
brew install --cask r44gh4v/tap/claudecodetoys
```

Homebrew asks once whether to trust this cask. Answer `y`.

## Update

```sh
brew update && brew upgrade --cask claudecodetoys
```

## Uninstall

```sh
brew uninstall --cask claudecodetoys
```

To also move the app's own data to the Bin (Claude Code's files are never touched):

```sh
brew uninstall --zap --cask claudecodetoys
brew untap r44gh4v/tap
```

## macOS will block the first start

The app is not notarised by Apple. After installing, and again after every update:

1. Open the app and close the warning.
2. Open System Settings, Privacy & Security, and click **Open Anyway** (shown for about an hour).

Only do this if you trust this project. With the GitHub command line tool (`gh`, signed in) you can check
that the installed download was built by this project:

```sh
gh attestation verify "$(brew --cache --cask r44gh4v/tap/claudecodetoys)" --repo r44gh4v/ClaudeCodeToys \
  --signer-workflow r44gh4v/ClaudeCodeToys/.github/workflows/release.yml
```

Homebrew does not support third-party taps. Report problems
[here](https://github.com/r44gh4v/ClaudeCodeToys/issues).

Licence: Apache-2.0.
