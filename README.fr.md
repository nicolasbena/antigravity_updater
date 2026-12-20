[English](README.md) | **Français**

# Antigravity Linux Installer (IDE + App + CLI)

Script unifié pour installer et mettre à jour **Google Antigravity** sous Linux (**Antigravity IDE**, **Antigravity App** et **Antigravity CLI** `agy`), compatible avec la majorité des distributions Linux populaires (Ubuntu, Debian, Linux Mint, Pop!_OS, Fedora, RHEL/Rocky, Arch Linux/Manjaro, openSUSE, Alpine).

## ⚡ Installation rapide (1 seule commande, rien à cloner !)

> [!TIP]
> **Prêt en quelques secondes !** Copiez-collez cette unique commande dans votre terminal pour installer ou mettre à jour **Antigravity IDE + App + CLI** automatiquement :
>
> ```bash
> curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash
> ```

Avec options (utilisez `bash -s --` pour passer des arguments) :

```bash
# Vérifier les versions disponibles sans rien modifier
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --check

# Installer/mettre à jour un ou plusieurs composants (--ide, --app, --cli)
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --ide

# Fermer automatiquement les instances en cours avant de tout mettre à jour
curl -fsSL https://raw.githubusercontent.com/nicolasbena/antigravity_updater/main/install.sh | bash -s -- --kill
```

## Fonctionnalités

* **Tout-en-un ou à la carte** : installe/met à jour les 3 composants par défaut, ou uniquement ceux demandés (`--ide`, `--app`, `--cli`).
* **Vérification des processus avant mise à jour** : détecte si IDE, App ou CLI est en cours d'exécution avant d'écraser les fichiers (propose la fermeture, ou utilise `--kill` / bloque proprement en mode non-interactif).
* **Aucune collision** : `antigravity` lance **Antigravity App** (`/usr/local/bin/antigravity`), `antigravity-ide` / `agy-ide` lance **Antigravity IDE** (`~/.local/bin/antigravity-ide`), et `agy` lance **Antigravity CLI** (`~/.local/bin/agy`).
* **Multi-architectures & multi-distros** : supporte `x86_64` (`amd64`) et `aarch64` (`arm64`), ainsi que `musl` pour le CLI.
* **Vérification d'intégrité** : contrôle `sha512sum` sur l'archive CLI et validation des fichiers extraits pour IDE et App.

## Prérequis

* `bash`
* `curl` ou `wget`
* `tar` et `gzip`
* `sudo` (uniquement pour `--app`, qui s'installe dans `/opt/antigravity` avec le bit setuid sur `chrome-sandbox`)

## Utilisation

```bash
chmod +x install.sh

# Installer ou mettre à jour TOUT (IDE + App + CLI)
./install.sh

# Vérifier les versions disponibles sans rien modifier
./install.sh --check

# Installer ou mettre à jour un ou plusieurs composants spécifiques
./install.sh --ide
./install.sh --app
./install.sh --cli
./install.sh --ide --cli

# Fermer automatiquement les programmes en cours avant mise à jour
./install.sh --kill

# Forcer la réinstallation même si déjà à jour
./install.sh --force
```

## Options

| Option | Description |
| --- | --- |
| `--ide` | Installe / met à jour **Antigravity IDE** (`~/.local/share/antigravity-ide`) |
| `--app` | Installe / met à jour **Antigravity App** (`/opt/antigravity`) |
| `--cli` | Installe / met à jour **Antigravity CLI** (`~/.local/bin/agy`) |
| `-c`, `--check` | Affiche les versions installées et en ligne sans rien modifier |
| `-f`, `--force` | Force la réinstallation même si la version est déjà à jour |
| `-k`, `--kill` | Ferme automatiquement les instances actives avant la mise à jour |
| `-y`, `--yes` | Mode non-interactif (ne pose pas de question) |
| `-h`, `--help` | Affiche l'aide |

## Emplacements d'installation

* **Antigravity IDE** : `~/.local/share/antigravity-ide` + `~/.local/bin/{antigravity-ide,agy-ide}` + `~/.local/share/applications/antigravity-ide.desktop`
* **Antigravity App** : `/opt/antigravity` + `/usr/local/bin/antigravity` + `~/.local/share/applications/antigravity.desktop`
* **Antigravity CLI** : `~/.local/bin/agy`

Assurez-vous que `~/.local/bin` et `/usr/local/bin` figurent dans votre `$PATH`.
