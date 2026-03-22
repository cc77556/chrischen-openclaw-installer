# 🦞 OpenClaw Installer

One-line installer for [OpenClaw](https://docs.openclaw.ai) — your personal AI agent that connects to Discord, LINE, Telegram, and more.

## Quick Install

**macOS / Linux / WSL2:**

```bash
curl -fsSL https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.sh | bash
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.ps1 | iex
```

## What it does

1. Detects your OS and package manager
2. Installs Node.js 22+ (if missing)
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
| **Windows (native)** | **winget / Chocolatey / Scoop / direct** | **Task Scheduler / manual** |

## Test Mode

Want to try without affecting your existing setup?

**macOS / Linux / WSL2:**

```bash
curl -fsSL https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.sh | bash -s -- --profile test
```

**Windows (PowerShell):**

```powershell
powershell -ExecutionPolicy Bypass -Command "& { irm https://raw.githubusercontent.com/cc77556/chrischen-openclaw-installer/main/install-openclaw.ps1 -OutFile install.ps1; .\install.ps1 -Profile test; Remove-Item install.ps1 }"
```

Clean up after testing:

```bash
# macOS
rm -rf ~/.openclaw-test ~/Library/LaunchAgents/ai.openclaw-test.*

# Linux
rm -rf ~/.openclaw-test
systemctl --user stop openclaw-gateway 2>/dev/null
```

```powershell
# Windows
Remove-Item -Recurse -Force "$env:USERPROFILE\.openclaw-test"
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

- macOS 12+ / Ubuntu 20.04+ / Fedora 38+ / Arch / WSL2 / Windows 10+
- Internet connection
- An AI model API key (Anthropic, Google Gemini, or Groq)

## License

MIT
