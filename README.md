**English** | [Français](README.fr.md)

# Antigravity Linux Installer (IDE + App + CLI)

Unified installer and updater for **Google Antigravity** on Linux (**Antigravity IDE**, **Antigravity App**, and **Antigravity CLI** `agy`), compatible with popular Linux distributions (Ubuntu, Debian, Linux Mint, Pop!_OS, Fedora, RHEL/Rocky, Arch Linux/Manjaro, openSUSE, Alpine).

> [!NOTE]
> Unofficial community installer script. The MIT license in this repository applies only to this script; Google Antigravity binaries remain subject to Google's terms.

## ⚡ Quick Install (1 command, nothing to clone!)

> [!TIP]
> **Ready in seconds!** Copy and paste this single command in your terminal to install or update **Antigravity IDE + App + CLI** automatically:
>
> ```bash
> curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash
> ```

With options (use `bash -s --` to pass arguments):

```bash
# Check available versions without modifying anything
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --check

# Install/update only one or more components (--ide, --app, --cli)
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --ide

# Close running instances automatically before updating everything
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --kill
```

## Features

* **All-in-one or selective**: installs/updates all 3 components by default, or only the ones you specify (`--ide`, `--app`, `--cli`).
* **Running-process check before updating**: detects whether IDE, App, or CLI is currently running before overwriting files (prompts to close, or auto-closes with `--kill`, or safely aborts in non-interactive mode).
* **No binary collisions**: `antigravity` launches **Antigravity App** (`/usr/local/bin/antigravity`), `antigravity-ide` / `agy-ide` launches **Antigravity IDE** (`~/.local/bin/antigravity-ide`), and `agy` launches **Antigravity CLI** (`~/.local/bin/agy`).
* **Multi-arch & multi-distro**: supports `x86_64` (`amd64`) and `aarch64` (`arm64`), plus `musl` builds for the CLI.
* **Integrity checks**: verifies `sha512sum` on the CLI archive and validates extracted binaries for IDE and App.

## Requirements

* `bash`
* `curl` or `wget`
* `tar` and `gzip`
* `sudo` (only required for `--app`, which installs into `/opt/antigravity` with setuid `4755` on `chrome-sandbox`)

## Usage

```bash
chmod +x install.sh

# Install or update ALL components (IDE + App + CLI)
./install.sh

# Check installed vs latest available versions without making changes
./install.sh --check

# Install or update specific component(s)
./install.sh --ide
./install.sh --app
./install.sh --cli
./install.sh --ide --cli

# Automatically close running instances before updating
./install.sh --kill

# Force reinstall even if already up to date
./install.sh --force
```

## Options

| Option | Description |
| --- | --- |
| `--ide` | Install / update **Antigravity IDE** (`~/.local/share/antigravity-ide`) |
| `--app` | Install / update **Antigravity App** (`/opt/antigravity`) |
| `--cli` | Install / update **Antigravity CLI** (`~/.local/bin/agy`) |
| `-c`, `--check` | Check installed and online versions without modifying anything |
| `-f`, `--force` | Force reinstall even if already on the latest version |
| `-k`, `--kill` | Automatically close running instances before updating |
| `-y`, `--yes` | Non-interactive mode (do not prompt) |
| `-h`, `--help` | Show help message |

## Install Locations

* **Antigravity IDE**: `~/.local/share/antigravity-ide` + `~/.local/bin/{antigravity-ide,agy-ide}` + `~/.local/share/applications/antigravity-ide.desktop`
* **Antigravity App**: `/opt/antigravity` + `/usr/local/bin/antigravity` + `~/.local/share/applications/antigravity.desktop`
* **Antigravity CLI**: `~/.local/bin/agy`

Make sure `~/.local/bin` and `/usr/local/bin` are included in your `$PATH`.
