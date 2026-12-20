#!/usr/bin/env bash
#
# install.sh — Installateur & outil de mise à jour unifié pour Google Antigravity sous Linux
# Composants supportés : Antigravity IDE, Antigravity App, Antigravity CLI (agy)
# Compatible : Ubuntu, Debian, Linux Mint, Pop!_OS, Fedora, RHEL/Rocky, Arch/Manjaro, openSUSE, etc.
#
set -euo pipefail

VERSION_SCRIPT="1.0.0"

# ==============================================================================
# Couleurs & Logging
# ==============================================================================
if [ -t 1 ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    BOLD='\033[1m'
    NC='\033[0m'
else
    RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' NC=''
fi

log_info()    { echo -e "${BLUE}ℹ${NC} $*"; }
log_success() { echo -e "${GREEN}✔${NC} ${BOLD}$*${NC}"; }
log_warn()    { echo -e "${YELLOW}⚠${NC} $*"; }
log_error()   { echo -e "${RED}✖${NC} ${BOLD}$*${NC}" >&2; }

# ==============================================================================
# Constantes & Chemins
# ==============================================================================
DOWNLOAD_PAGE_URL="https://antigravity.google/download"
CLI_MANIFEST_BASE="https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests"

# IDE (espace utilisateur)
IDE_INSTALL_DIR="${HOME}/.local/share/antigravity-ide"
USER_BIN_DIR="${HOME}/.local/bin"
DESKTOP_DIR="${HOME}/.local/share/applications"
PIXMAPS_DIR="${HOME}/.local/share/pixmaps"
ICONS_DIR="${HOME}/.local/share/icons/hicolor/1024x1024/apps"
COMPLETIONS_DIR="${HOME}/.local/share/bash-completion/completions"

# App (système)
APP_INSTALL_DIR="/opt/antigravity"
APP_SYS_BIN="/usr/local/bin/antigravity"

# CLI
CLI_BIN_DIR="${USER_BIN_DIR}"
CLI_BIN_PATH="${CLI_BIN_DIR}/agy"

# ==============================================================================
# Aide
# ==============================================================================
show_help() {
    cat << HEOF
Antigravity Linux Installer v${VERSION_SCRIPT}
Installe ou met à jour Google Antigravity (IDE, App, CLI) sur Linux.

Usage:
  $(basename "$0") [COMPOSANTS] [OPTIONS]

Composants (si aucun n'est spécifié, TOUT est installé/mis à jour) :
  --ide             Installe / met à jour Antigravity IDE (~/.local/share/antigravity-ide)
  --app             Installe / met à jour Antigravity App (/opt/antigravity, nécessite sudo)
  --cli             Installe / met à jour Antigravity CLI (~/.local/bin/agy)

Options :
  -c, --check       Vérifie les versions installées et disponibles sans rien modifier
  -f, --force       Force la réinstallation même si la version est déjà à jour
  -k, --kill        Ferme automatiquement les instances en cours avant mise à jour
  -y, --yes         Mode non-interactif (refuse la maj si un programme tourne sans --kill)
  -h, --help        Affiche cette aide

Exemples :
  $(basename "$0")                  # Installe ou met à jour IDE + App + CLI
  $(basename "$0") --ide            # Uniquement Antigravity IDE
  $(basename "$0") --app --cli      # Antigravity App + CLI
  $(basename "$0") --check          # Vérifie les versions disponibles
  $(basename "$0") --kill           # Ferme les apps lancées puis met tout à jour
HEOF
}

# ==============================================================================
# Détection plateforme, distro et prérequis
# ==============================================================================
detect_platform() {
    if [ "$(uname -s)" != "Linux" ]; then
        log_error "Ce script est prévu uniquement pour Linux."
        exit 1
    fi

    local arch
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64)
            TARGET_ARCH="linux-x64"
            CLI_ARCH="amd64"
            ;;
        aarch64|arm64)
            TARGET_ARCH="linux-arm"
            CLI_ARCH="arm64"
            ;;
        *)
            log_error "Architecture non supportée : $arch"
            exit 1
            ;;
    esac

    if [ -f "/lib/libc.musl-x86_64.so.1" ] || [ -f "/lib/libc.musl-aarch64.so.1" ] || ldd /bin/ls 2>&1 | grep -q musl; then
        CLI_PLATFORM="linux_${CLI_ARCH}_musl"
    else
        CLI_PLATFORM="linux_${CLI_ARCH}"
    fi

    DISTRO_ID="linux"
    if [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        DISTRO_ID="$(. /etc/os-release && echo "${ID:-linux}")"
    fi
}

check_dependencies() {
    local missing=()
    for cmd in tar gzip grep sed mktemp find; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
    done

    if command -v curl >/dev/null 2>&1; then
        DOWNLOADER="curl"
    elif command -v wget >/dev/null 2>&1; then
        DOWNLOADER="wget"
    else
        missing+=("curl (ou wget)")
    fi

    if [ ${#missing[@]} -gt 0 ]; then
        log_error "Dépendances manquantes : ${missing[*]}"
        case "$DISTRO_ID" in
            ubuntu|debian|linuxmint|pop|elementary|zorin)
                log_info "Installez-les avec : sudo apt update && sudo apt install -y curl tar gzip"
                ;;
            fedora|rhel|rocky|almalinux|centos)
                log_info "Installez-les avec : sudo dnf install -y curl tar gzip"
                ;;
            arch|manjaro|endeavouros|garuda)
                log_info "Installez-les avec : sudo pacman -S --needed curl tar gzip"
                ;;
            opensuse*|suse*)
                log_info "Installez-les avec : sudo zypper install -y curl tar gzip"
                ;;
            alpine)
                log_info "Installez-les avec : sudo apk add curl tar gzip bash"
                ;;
        esac
        exit 1
    fi
}

fetch_text() {
    local url="$1"
    if [ "$DOWNLOADER" = "curl" ]; then
        curl -fsSL --compressed "$url"
    else
        wget -q -O - "$url"
    fi
}

download_file() {
    local url="$1"
    local dest="$2"
    if [ "$DOWNLOADER" = "curl" ]; then
        curl -fL --progress-bar "$url" -o "$dest"
    else
        wget -q --show-progress "$url" -O "$dest"
    fi
}

run_as_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        log_error "'sudo' est requis pour installer dans ${APP_INSTALL_DIR}."
        exit 1
    fi
}

# ==============================================================================
# Vérification des processus en cours avant mise à jour
# ==============================================================================
ensure_not_running() {
    local label="$1"
    local pattern="$2"
    local pids=""

    if command -v pgrep >/dev/null 2>&1; then
        pids="$(pgrep -f "$pattern" 2>/dev/null | grep -v "^$$\$" || true)"
    else
        pids="$(ps -eo pid=,args= | grep -F "$pattern" | grep -v grep | awk '{print $1}' || true)"
    fi

    if [ -z "$pids" ]; then
        return 0
    fi

    log_warn "${label} est actuellement en cours d'exécution (PID: $(echo "$pids" | tr '\n' ' ' | sed 's/ $//'))."

    if [ "$AUTO_KILL" = true ]; then
        log_info "Fermeture de ${label}..."
        echo "$pids" | xargs -r kill -TERM 2>/dev/null || true
        sleep 2
        if command -v pgrep >/dev/null 2>&1 && pgrep -f "$pattern" >/dev/null 2>&1; then
            echo "$pids" | xargs -r kill -KILL 2>/dev/null || true
            sleep 1
        fi
        log_success "${label} fermé."
        return 0
    fi

    if [ "$NON_INTERACTIVE" = false ] && [ -t 0 ]; then
        read -r -p "Voulez-vous fermer ${label} maintenant pour continuer la mise à jour ? [o/N] " reply
        case "$reply" in
            [oOyY]|[oO][uU][iI]|[yY][eE][sS])
                echo "$pids" | xargs -r kill -TERM 2>/dev/null || true
                sleep 2
                if command -v pgrep >/dev/null 2>&1 && pgrep -f "$pattern" >/dev/null 2>&1; then
                    echo "$pids" | xargs -r kill -KILL 2>/dev/null || true
                    sleep 1
                fi
                log_success "${label} fermé."
                return 0
                ;;
        esac
    fi

    log_error "Mise à jour annulée pour ${label} : fermez l'application d'abord ou relancez avec --kill."
    return 1
}

# ==============================================================================
# Récupération de la page de téléchargement (partagée IDE + App)
# ==============================================================================
PAGE_HTML=""
ensure_download_page() {
    if [ -z "$PAGE_HTML" ]; then
        log_info "Récupération des versions en ligne depuis ${DOWNLOAD_PAGE_URL}..."
        PAGE_HTML="$(fetch_text "$DOWNLOAD_PAGE_URL" || true)"
        if [ -z "$PAGE_HTML" ]; then
            log_error "Impossible de contacter ${DOWNLOAD_PAGE_URL}."
            exit 1
        fi
    fi
}

# ==============================================================================
# 1. Antigravity IDE
# ==============================================================================
get_ide_installed_version() {
    local product_json="${IDE_INSTALL_DIR}/resources/app/product.json"
    if [ -f "$product_json" ]; then
        grep -m1 '"ideVersion"' "$product_json" | sed -E 's/.*"ideVersion"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' || echo "inconnue"
    else
        echo "aucune"
    fi
}

process_ide() {
    echo ""
    log_info "=== Antigravity IDE ==="
    local current latest url
    current="$(get_ide_installed_version)"
    log_info "Version installée : ${BOLD}${current}${NC}"

    ensure_download_page
    url="$(echo "$PAGE_HTML" | grep -oE "https://[^\"]*${TARGET_ARCH}/Antigravity%20IDE\.tar\.gz" | head -n 1 || true)"
    if [ -z "$url" ]; then
        log_error "Lien de téléchargement IDE introuvable pour ${TARGET_ARCH}."
        return 1
    fi

    latest="$(echo "$url" | sed -nE 's|.*/stable/([0-9.]+)-.*|\1|p')"
    [ -n "$latest" ] || latest="$(echo "$url" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1 || echo "disponible")"
    log_info "Dernière version  : ${BOLD}${latest}${NC}"

    if [ "$current" != "aucune" ] && [ "$current" = "$latest" ] && [ "$FORCE_INSTALL" = false ]; then
        log_success "Antigravity IDE est déjà à jour (${current})."
        return 0
    fi

    if [ "$CHECK_ONLY" = true ]; then
        log_warn "Mise à jour disponible pour Antigravity IDE : ${current} -> ${latest}"
        return 0
    fi

    ensure_not_running "Antigravity IDE" "${IDE_INSTALL_DIR}/antigravity-ide" || return 1

    local tmp_dir archive staging backup
    tmp_dir="$(mktemp -d -t antigravity-ide-XXXXXX)"
    archive="${tmp_dir}/antigravity-ide.tar.gz"
    staging="${tmp_dir}/extracted"
    mkdir -p "$staging"

    log_info "Téléchargement : ${CYAN}${url}${NC}"
    download_file "$url" "$archive"

    log_info "Extraction..."
    tar -xzf "$archive" -C "$staging" --strip-components=1

    if [ ! -f "${staging}/resources/app/product.json" ] || [ ! -x "${staging}/antigravity-ide" ]; then
        log_error "Archive IDE invalide ou corrompue."
        rm -rf "$tmp_dir"
        return 1
    fi

    mkdir -p "${HOME}/.local/share"
    backup="${IDE_INSTALL_DIR}.bak"
    if [ -d "$IDE_INSTALL_DIR" ]; then
        rm -rf "$backup"
        mv "$IDE_INSTALL_DIR" "$backup"
    fi
    mv "$staging" "$IDE_INSTALL_DIR"
    rm -rf "$backup" "$tmp_dir"

    mkdir -p "$USER_BIN_DIR"
    ln -sf "${IDE_INSTALL_DIR}/bin/antigravity-ide" "${USER_BIN_DIR}/antigravity-ide"
    ln -sf "${IDE_INSTALL_DIR}/bin/antigravity-ide" "${USER_BIN_DIR}/agy-ide"

    mkdir -p "$PIXMAPS_DIR" "$ICONS_DIR"
    local icon_src="${IDE_INSTALL_DIR}/resources/app/resources/linux/code.png"
    if [ -f "$icon_src" ]; then
        cp -f "$icon_src" "${PIXMAPS_DIR}/antigravity-ide.png"
        cp -f "$icon_src" "${ICONS_DIR}/antigravity-ide.png"
    fi

    mkdir -p "$DESKTOP_DIR"
    cat << DEOF > "${DESKTOP_DIR}/antigravity-ide.desktop"
[Desktop Entry]
Name=Antigravity IDE
Comment=Google Antigravity IDE - Experience liftoff
GenericName=Integrated Development Environment
Exec=${IDE_INSTALL_DIR}/antigravity-ide %F
Icon=${PIXMAPS_DIR}/antigravity-ide.png
Type=Application
StartupNotify=true
StartupWMClass=antigravity-ide
Categories=Development;IDE;TextEditor;
MimeType=text/plain;inode/directory;application/x-antigravity-workspace;
Actions=new-empty-window;
Keywords=vscode;antigravity;ide;ai;developer;

[Desktop Action new-empty-window]
Name=New Empty Window
Name[fr]=Nouvelle fenêtre vide
Exec=${IDE_INSTALL_DIR}/antigravity-ide --new-window %F
Icon=${PIXMAPS_DIR}/antigravity-ide.png
DEOF

    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
    fi

    if [ -d "${IDE_INSTALL_DIR}/resources/completions/bash" ]; then
        mkdir -p "$COMPLETIONS_DIR"
        cp -f "${IDE_INSTALL_DIR}/resources/completions/bash/antigravity-ide" "${COMPLETIONS_DIR}/antigravity-ide" 2>/dev/null || true
    fi

    log_success "Antigravity IDE installé/mis à jour : $(get_ide_installed_version)"
}

# ==============================================================================
# 2. Antigravity App
# ==============================================================================
get_app_installed_version() {
    if [ -f "${APP_INSTALL_DIR}/.antigravity-version" ]; then
        cat "${APP_INSTALL_DIR}/.antigravity-version"
    elif [ -x "${APP_INSTALL_DIR}/antigravity-app" ] || [ -x "${APP_INSTALL_DIR}/antigravity" ]; then
        if [ -f "${APP_INSTALL_DIR}/version" ]; then
            echo "installée (Electron $(tr -d '[:space:]' < "${APP_INSTALL_DIR}/version"))"
        else
            echo "installée"
        fi
    else
        echo "aucune"
    fi
}

process_app() {
    echo ""
    log_info "=== Antigravity App ==="
    local current latest url
    current="$(get_app_installed_version)"
    log_info "Version installée : ${BOLD}${current}${NC}"

    ensure_download_page
    url="$(echo "$PAGE_HTML" | grep -oE "https://[^\"]*${TARGET_ARCH}/Antigravity\.tar\.gz" | head -n 1 || true)"
    if [ -z "$url" ]; then
        log_error "Lien de téléchargement App introuvable pour ${TARGET_ARCH}."
        return 1
    fi

    latest="$(echo "$url" | sed -nE 's|.*/antigravity-hub/([0-9.]+)-.*|\1|p')"
    [ -n "$latest" ] || latest="$(echo "$url" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1 || echo "disponible")"
    log_info "Dernière version  : ${BOLD}${latest}${NC}"

    if [ "$current" != "aucune" ] && [ "$current" = "$latest" ] && [ "$FORCE_INSTALL" = false ]; then
        log_success "Antigravity App est déjà à jour (${current})."
        return 0
    fi

    if [ "$CHECK_ONLY" = true ]; then
        log_warn "Mise à jour disponible pour Antigravity App : ${current} -> ${latest}"
        return 0
    fi

    ensure_not_running "Antigravity App" "${APP_INSTALL_DIR}/antigravity-app" || return 1

    local tmp_dir archive extracted bin_target
    tmp_dir="$(mktemp -d -t antigravity-app-XXXXXX)"
    archive="${tmp_dir}/Antigravity.tar.gz"

    log_info "Téléchargement : ${CYAN}${url}${NC}"
    download_file "$url" "$archive"

    log_info "Extraction..."
    tar -xzf "$archive" -C "$tmp_dir"
    extracted="$(find "$tmp_dir" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
    if [ -z "$extracted" ]; then
        log_error "Aucun dossier trouvé dans l'archive Antigravity App."
        rm -rf "$tmp_dir"
        return 1
    fi

    log_info "Installation dans ${APP_INSTALL_DIR} (droits administrateur requis)..."
    run_as_root rm -rf "$APP_INSTALL_DIR"
    run_as_root mv "$extracted" "$APP_INSTALL_DIR"
    run_as_root chown -R root:root "$APP_INSTALL_DIR"
    if [ -f "${APP_INSTALL_DIR}/chrome-sandbox" ]; then
        run_as_root chmod 4755 "${APP_INSTALL_DIR}/chrome-sandbox"
    fi

    echo "$latest" | run_as_root tee "${APP_INSTALL_DIR}/.antigravity-version" >/dev/null

    if [ -x "${APP_INSTALL_DIR}/antigravity-app" ]; then
        bin_target="${APP_INSTALL_DIR}/antigravity-app"
    elif [ -x "${APP_INSTALL_DIR}/antigravity" ]; then
        bin_target="${APP_INSTALL_DIR}/antigravity"
    else
        log_error "Binaire introuvable dans ${APP_INSTALL_DIR}."
        rm -rf "$tmp_dir"
        return 1
    fi
    run_as_root mkdir -p /usr/local/bin
    run_as_root ln -sf "$bin_target" "$APP_SYS_BIN"

    # Nettoyer un éventuel lien ~/.local/bin/antigravity qui masquerait /usr/local/bin/antigravity
    if [ -L "${USER_BIN_DIR}/antigravity" ]; then
        rm -f "${USER_BIN_DIR}/antigravity"
    fi

    local app_icon="applications-development"
    if [ -f "${PIXMAPS_DIR}/antigravity.png" ]; then
        app_icon="${PIXMAPS_DIR}/antigravity.png"
    elif [ -f "${PIXMAPS_DIR}/antigravity-ide.png" ]; then
        app_icon="${PIXMAPS_DIR}/antigravity-ide.png"
    fi

    mkdir -p "$DESKTOP_DIR"
    cat << DEOF > "${DESKTOP_DIR}/antigravity.desktop"
[Desktop Entry]
Name=Antigravity App
Comment=Google Antigravity App
GenericName=AI Development Hub
Exec=${APP_SYS_BIN} %U
Icon=${app_icon}
Type=Application
StartupNotify=true
StartupWMClass=antigravity-app
Categories=Development;IDE;
Keywords=antigravity;app;ai;
DEOF

    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
    fi

    rm -rf "$tmp_dir"
    log_success "Antigravity App installé/mis à jour : ${latest}"
}

# ==============================================================================
# 3. Antigravity CLI (agy)
# ==============================================================================
get_cli_installed_version() {
    if [ -x "$CLI_BIN_PATH" ]; then
        "$CLI_BIN_PATH" --version 2>/dev/null | head -n 1 || echo "inconnue"
    elif [ -x "${HOME}/.gemini/bin/agy" ]; then
        "${HOME}/.gemini/bin/agy" --version 2>/dev/null | head -n 1 || echo "inconnue"
    else
        echo "aucune"
    fi
}

process_cli() {
    echo ""
    log_info "=== Antigravity CLI (agy) ==="
    local current manifest latest url expected_sha512
    current="$(get_cli_installed_version)"
    log_info "Version installée : ${BOLD}${current}${NC}"

    manifest="$(fetch_text "${CLI_MANIFEST_BASE}/${CLI_PLATFORM}.json" || true)"
    if [ -z "$manifest" ]; then
        log_error "Impossible de récupérer le manifeste CLI (${CLI_PLATFORM})."
        return 1
    fi

    latest="$(echo "$manifest" | grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' | sed -E 's/.*"([^"]+)"$/\1/' | head -n 1)"
    url="$(echo "$manifest" | grep -oE '"url"[[:space:]]*:[[:space:]]*"[^"]+"' | sed -E 's/.*"([^"]+)"$/\1/' | head -n 1)"
    expected_sha512="$(echo "$manifest" | grep -oE '"sha512"[[:space:]]*:[[:space:]]*"[^"]+"' | sed -E 's/.*"([^"]+)"$/\1/' | head -n 1 || true)"

    if [ -z "$latest" ] || [ -z "$url" ]; then
        log_error "Manifeste CLI invalide."
        return 1
    fi
    log_info "Dernière version  : ${BOLD}${latest}${NC}"

    if [ "$current" != "aucune" ] && [ "$current" = "$latest" ] && [ "$FORCE_INSTALL" = false ]; then
        log_success "Antigravity CLI est déjà à jour (${current})."
        return 0
    fi

    if [ "$CHECK_ONLY" = true ]; then
        log_warn "Mise à jour disponible pour Antigravity CLI : ${current} -> ${latest}"
        return 0
    fi

    ensure_not_running "Antigravity CLI (agy)" "(^|/)(agy)( |$)" || return 1

    local tmp_dir archive actual_sha512 bin_found
    tmp_dir="$(mktemp -d -t antigravity-cli-XXXXXX)"
    archive="${tmp_dir}/cli.tar.gz"

    log_info "Téléchargement : ${CYAN}${url}${NC}"
    download_file "$url" "$archive"

    if [ -n "$expected_sha512" ] && command -v sha512sum >/dev/null 2>&1; then
        actual_sha512="$(sha512sum "$archive" | awk '{print $1}')"
        if [ "$actual_sha512" != "$expected_sha512" ]; then
            log_error "Échec de vérification SHA-512 pour l'archive CLI."
            rm -rf "$tmp_dir"
            return 1
        fi
        log_info "Intégrité SHA-512 vérifiée."
    fi

    tar -xzf "$archive" -C "$tmp_dir"
    bin_found="$(find "$tmp_dir" -type f -name "agy" | head -n 1)"
    if [ -z "$bin_found" ]; then
        log_error "Binaire 'agy' introuvable dans l'archive."
        rm -rf "$tmp_dir"
        return 1
    fi

    mkdir -p "$CLI_BIN_DIR"
    chmod +x "$bin_found"
    mv -f "$bin_found" "$CLI_BIN_PATH"
    rm -rf "$tmp_dir"

    log_success "Antigravity CLI installé/mis à jour : $("$CLI_BIN_PATH" --version 2>/dev/null | head -n 1 || echo "$latest")"
}

# ==============================================================================
# Parsing des arguments
# ==============================================================================
DO_IDE=false
DO_APP=false
DO_CLI=false
CHECK_ONLY=false
FORCE_INSTALL=false
AUTO_KILL=false
NON_INTERACTIVE=false

while [ $# -gt 0 ]; do
    case "$1" in
        --ide)  DO_IDE=true ;;
        --app)  DO_APP=true ;;
        --cli)  DO_CLI=true ;;
        -c|--check) CHECK_ONLY=true ;;
        -f|--force) FORCE_INSTALL=true ;;
        -k|--kill)  AUTO_KILL=true ;;
        -y|--yes)   NON_INTERACTIVE=true ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            log_error "Option inconnue : $1"
            show_help
            exit 1
            ;;
    esac
    shift
done

# Si aucun composant n'est précisé, on installe/met à jour tout
if [ "$DO_IDE" = false ] && [ "$DO_APP" = false ] && [ "$DO_CLI" = false ]; then
    DO_IDE=true
    DO_APP=true
    DO_CLI=true
fi

detect_platform
check_dependencies

STATUS=0
[ "$DO_IDE" = true ] && { process_ide || STATUS=1; }
[ "$DO_APP" = true ] && { process_app || STATUS=1; }
[ "$DO_CLI" = true ] && { process_cli || STATUS=1; }

echo ""
if [ "$STATUS" -eq 0 ]; then
    log_success "Opération terminée."
else
    log_warn "Opération terminée avec au moins un avertissement ou échec."
fi
exit "$STATUS"
