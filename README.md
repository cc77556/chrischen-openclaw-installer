# 🦞 OpenClaw Installer

One-line installer for [OpenClaw](https://docs.openclaw.ai) — your personal AI agent that connects to Discord, LINE, Telegram, and more.

## Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.sh | bash
```

## What it does

1. Installs [Homebrew](https://brew.sh) (macOS only, if missing)
2. Installs Node.js 22+ (via your system's package manager)
3. Installs OpenClaw (`npm install -g openclaw`)
4. Walks you through AI model setup (Anthropic Claude / Google Gemini / Groq)
5. Starts the Gateway background service
6. Verifies everything works

## Supported Platforms

| Platform | Package Manager | Daemon |
|----------|----------------|--------|
| macOS (Apple Silicon / Intel) | Homebrew | launchd |
| Ubuntu / Debian / Mint | apt (NodeSource) | systemd |
| Fedora / RHEL / Rocky | dnf (NodeSource) | systemd |
| Arch / Manjaro | pacman | systemd |
| openSUSE | zypper | systemd |
| Windows WSL2 | apt | systemd / manual |

## Test Mode

Want to try without affecting your existing setup?

```bash
curl -fsSL https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.sh | bash -s -- --profile test
```

Clean up after testing:

```bash
# macOS
rm -rf ~/.openclaw-test ~/Library/LaunchAgents/ai.openclaw-test.*

# Linux
rm -rf ~/.openclaw-test
systemctl --user stop openclaw-gateway 2>/dev/null
```

## After Installation

```bash
# Talk to your AI agent
openclaw agent -m "Hello!"

# Connect Discord / LINE / Telegram
openclaw configure --section channels

# Change AI model
openclaw configure --section model

# Health check
openclaw doctor
```

## Requirements

- macOS 12+ / Ubuntu 20.04+ / Fedora 38+ / Arch / WSL2
- Internet connection
- An AI model API key (Anthropic, Google Gemini, or Groq)

## License

MIT
