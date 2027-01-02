#!/usr/bin/env bash
# Polyglot installer for Bash (Linux/Termux/macOS) and PowerShell (Windows).

function REM() { return; }
REM @'
REM '; : << "BASH"
BASH

# Logging helpers
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; }

log_info "Initializing setup..."

# Argument parsing
FORCE=false
DRY_RUN=false
ONLY=""
DEFAULT_COMPONENTS="packages shell guidelines agents skills system firefox"
ALL_COMPONENTS="$DEFAULT_COMPONENTS ssh-login"
while [ $# -gt 0 ]; do
    case $1 in
        --force|-f)
            FORCE=true
            log_info "Force flag enabled (reinstalls tools; configs are never overwritten)."
            ;;
        --dry-run) DRY_RUN=true ;;
        --only)
            [ -n "$2" ] || { log_error "--only needs a list: $ALL_COMPONENTS"; exit 1; }
            ONLY="$2"
            shift
            ;;
        --only=*) ONLY="${1#--only=}" ;;
    esac
    shift
done

# Checklist on the terminal: arrows move, space ticks, Enter applies.
choose_components() {
    local names=($ALL_COMPONENTS)
    local labels=("tools, runtimes and fonts" "shell, git, terminal and editor files"
        "your block in the AI guideline files" "AI agent settings" "agent skills"
        "SSH client, Docker, containers" "Firefox user.js and theme"
        "key-only SSH logins: passwords OFF for every user (Debian/Fedora)")
    local on=(1 1 1 1 1 1 1 0)
    local cur=0 drawn=0 count=${#names[@]} i mark pointer key rest all
    echo "What should I apply?  (arrows move, space ticks, a all/none, Enter applies, q quits)"
    while :; do
        [ "$drawn" = 1 ] && printf '\033[%dA' "$count"
        drawn=1
        for ((i = 0; i < count; i++)); do
            mark=' '; [ "${on[i]}" = 1 ] && mark=x
            pointer=' '; [ "$i" = "$cur" ] && pointer='>'
            printf '\r\033[K%s [%s] %-11s %s\n' "$pointer" "$mark" "${names[i]}" "${labels[i]}"
        done
        IFS= read -rsn1 key < /dev/tty || exit 1
        if [ "$key" = $'\033' ]; then
            IFS= read -rsn2 -t 1 rest < /dev/tty
            case $rest in *A) key=k ;; *B) key=j ;; esac
        fi
        case $key in
            k) cur=$(((cur + count - 1) % count)) ;;
            j) cur=$(((cur + 1) % count)) ;;
            ' ') on[cur]=$((1 - on[cur])) ;;
            a) # never ticks ssh-login: that one is always a deliberate choice
                all=0; for ((i = 0; i < 7; i++)); do [ "${on[i]}" = 1 ] || all=1; done
                for ((i = 0; i < 7; i++)); do on[i]=$all; done ;;
            q) echo "Cancelled; nothing was changed."; exit 0 ;;
            '') break ;;
        esac
    done
    for ((i = 0; i < count; i++)); do
        [ "${on[i]}" = 1 ] && ONLY="$ONLY ${names[i]}"
    done
    [ -n "$ONLY" ] || { echo "Nothing selected; nothing was changed."; exit 0; }
}

# curl | bash has no terminal on stdin, so ask on /dev/tty. Without a terminal the default is applied.
if [ -z "$ONLY" ] && [ -t 1 ] && { : < /dev/tty; } 2>/dev/null; then
    choose_components
fi
COMPONENTS=" $(echo "${ONLY:-$DEFAULT_COMPONENTS}" | tr ',' ' ') "
for component in $COMPONENTS; do
    case " $ALL_COMPONENTS " in
        *" $component "*) ;;
        *) log_error "Unknown component '$component'. Valid: $ALL_COMPONENTS"; exit 1 ;;
    esac
done
want() { case "$COMPONENTS" in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
log_info "Components:$COMPONENTS"
[ "$DRY_RUN" = true ] && log_info "Dry run: nothing will be written."

# OS and package manager detection
if [ -n "$TERMUX_VERSION" ] || command -v pkg &> /dev/null; then
    PACKAGER="pkg"
    OS="Termux"
elif command -v apt &> /dev/null || command -v apt-get &> /dev/null; then
    PACKAGER="apt"
    OS="Debian/Ubuntu"
elif command -v dnf &> /dev/null; then
    PACKAGER="dnf"
    OS="Fedora"
elif command -v pacman &> /dev/null; then
    PACKAGER="pacman"
    OS="Arch Linux"
elif command -v apk &> /dev/null; then
    PACKAGER="apk"
    OS="Alpine"
else
    PACKAGER="unknown"
    OS="unknown"
fi

log_info "Detected OS: $OS"
log_info "Detected Package Manager: $PACKAGER"

IS_PROOT_DISTRO=false
if uname -a | grep -q "PRoot-Distro"; then
    IS_PROOT_DISTRO=true
    log_info "PRoot-Distro environment detected."
fi

DOTFILES_DIR="$HOME/.akrista"

show_sudo_debian_remediation_message() {
    local reason="$1"
    echo ""
    echo -e "${RED}========================================================================"
    echo " SYSTEM CONFIGURATION ERROR"
    echo -e "========================================================================${NC}"
    if [ "$reason" = "root" ]; then
        echo " Error: Running dotfiles setup as root is not supported."
    elif [ "$reason" = "no_sudo" ]; then
        echo " Error: 'sudo' command not found."
    else
        echo " Error: Current user '$USER' does not have sudo privileges."
    fi
    echo ""
    echo " Steps to configure sudo on Debian:"
    echo ""
    echo " 1. Login with root and install sudo:"
    echo "    apt update && apt install -y sudo"
    echo ""
    echo " 2. Create the desired user:"
    echo "    useradd -m username"
    echo "    passwd username"
    echo ""
    echo " 3. Add user to sudo group:"
    echo "    usermod -aG sudo username"
    echo ""
    echo " 4. Ensure an editor is installed:"
    echo "    apt install -y neovim"
    echo ""
    echo " 5. Add user privilege with visudo:"
    echo "    visudo"
    echo "    # Add line under user privilege specification:"
    echo "    username ALL=(ALL:ALL) ALL"
    echo ""
    echo " 6. Switch to your user and rerun the installer:"
    echo "    su - username"
    echo "    cd ~/.username"
    echo "    ./install.ps1"
    echo -e "${RED}========================================================================${NC}"
    echo ""
}

has_sudo_privileges() {
    if ! command -v sudo &> /dev/null; then
        return 1
    fi
    if sudo -n true 2>/dev/null; then
        return 0
    fi
    if groups | grep -qE '\b(sudo|admin|wheel)\b'; then
        return 0
    fi
    local sudo_l_output
    sudo_l_output=$(sudo -n -l 2>&1)
    if echo "$sudo_l_output" | grep -qE "not in the sudoers|not allowed to run sudo"; then
        return 1
    fi
    log_info "Checking sudo access..."
    if sudo -v &> /dev/null; then
        return 0
    else
        return 1
    fi
}

link_file() {
    local source_file="$1"
    local target_file="$2"
    local name="$3"

    if [ "$DRY_RUN" = false ] && [ -L "$target_file" ] && [ ! -e "$target_file" ]; then
        log_warn "$name has a dangling symlink at $target_file. Cleaning up..."
        rm -f "$target_file"
    fi

    if [ ! -e "$source_file" ]; then
        [ "$DRY_RUN" = true ] || log_warn "Repository's $name not found at $source_file"
        return
    fi

    if [ -L "$target_file" ] && [ "$(readlink "$target_file")" = "$source_file" ]; then
        log_success "$name is already linked to the repository version."
    elif [ "$DRY_RUN" = true ]; then
        log_info "Would link $target_file -> $source_file"
    else
        log_info "Creating symlink for $name..."
        mkdir -p "$(dirname "$target_file")"
        if [ -e "$target_file" ] || [ -L "$target_file" ]; then
            local backup="$target_file.bak-$(date +%Y%m%d%H%M%S)"
            log_info "Backing up existing $target_file to $backup..."
            mv "$target_file" "$backup"
        fi
        ln -s "$source_file" "$target_file"
    fi
}

# Drops a link left by an older install whose source no longer exists in the repository.
remove_retired_link() {
    local target_file="$1"
    local old_source="$2"

    [ -L "$target_file" ] && [ "$(readlink "$target_file")" = "$old_source" ] || return 0
    if [ "$DRY_RUN" = true ]; then
        log_info "Would remove the retired link $target_file"
    else
        rm -f "$target_file"
        log_info "Removed the retired link $target_file"
    fi
}

# Apps such as Claude Code, Zed, OpenCode and agy rewrite their own settings file and replace a symlink with a
# regular file, so these files are never linked: a base file with the shared keys is merged into them.
# A legacy symlink left by an older install is turned into a regular file with the same content.
replace_legacy_symlink() {
    local live_file="$1"
    local name="$2"

    [ -L "$live_file" ] || return 0
    if [ -e "$live_file" ]; then
        log_info "Replacing legacy symlink for $name with a regular file (the app rewrites it)..."
        local tmp_file
        tmp_file="$(mktemp "$live_file.XXXXXX")" && cp -L "$live_file" "$tmp_file" && mv -f "$tmp_file" "$live_file"
    else
        rm -f "$live_file"
    fi
}

# Prints a JSON or JSONC object as plain JSON. Prints nothing when the file cannot be understood.
jsonc_to_json() {
    jq -Rs 'gsub("(?<s>\"(?:\\\\.|[^\"\\\\])*\")|//[^\n]*|/\\*[\\s\\S]*?\\*/"; .s // "")
        | gsub("(?<s>\"(?:\\\\.|[^\"\\\\])*\")|,(?=\\s*[}\\]])"; .s // "")
        | ltrimstr("\ufeff") | fromjson | objects' "$1" 2>/dev/null
}

# Enforces the shared keys of a tracked base file onto an app-owned JSON file. Only keys present in the base are
# touched (objects merge recursively, lists gain the missing entries, otherwise base wins); everything else
# (env, secrets, per-device plugins) is kept. The file is rewritten, after a timestamped backup, only when
# something actually changes. Comments in a JSONC file survive only in that backup.
merge_json_base() {
    local base_file="$1"
    local live_file="$2"
    local name="$3"

    if [ "$DRY_RUN" = false ]; then
        replace_legacy_symlink "$live_file" "$name"
    elif [ -L "$live_file" ]; then
        log_info "Would replace the symlink $live_file with a regular file"
    fi

    if [ ! -e "$live_file" ]; then
        if [ "$DRY_RUN" = true ]; then
            log_info "Would create $live_file"
        else
            log_info "Creating $name..."
            mkdir -p "$(dirname "$live_file")"
            cp "$base_file" "$live_file"
            chmod 600 "$live_file"
        fi
        return
    fi
    if ! command -v jq &> /dev/null; then
        log_warn "jq not found; skipping shared-key merge for $name"
        return
    fi

    local live_json base_json merged
    live_json="$(jsonc_to_json "$live_file")"
    base_json="$(jsonc_to_json "$base_file")"
    if [ -z "$live_json" ] || [ -z "$base_json" ]; then
        log_warn "$name could not be parsed; left untouched."
        return
    fi

    merged="$(printf '%s\n%s\n' "$live_json" "$base_json" | jq -s '
        def merge($a; $b):
            if ($a | type) == "object" and ($b | type) == "object" then
                reduce ($b | keys_unsorted[]) as $k ($a;
                    .[$k] = (if has($k) then merge(.[$k]; $b[$k]) else $b[$k] end))
            elif ($a | type) == "array" and ($b | type) == "array" then $a + ($b - $a)
            else $b end;
        merge(.[0]; .[1])')"

    if [ -z "$merged" ]; then
        log_warn "Could not merge $name; left untouched."
    elif [ "$(printf '%s' "$merged" | jq -S .)" = "$(printf '%s' "$live_json" | jq -S .)" ]; then
        log_success "$name already matches the shared settings."
    elif [ "$DRY_RUN" = true ]; then
        log_info "Would update $live_file"
    else
        local backup="$live_file.bak-$(date +%Y%m%d%H%M%S)"
        cp -p "$live_file" "$backup"
        printf '%s\n' "$merged" > "$live_file"
        chmod 600 "$live_file"
        log_info "Applied shared settings to $name (backup: $backup)"
    fi
}

# Keeps the shared guidelines in a marked block of a real file; everything outside the markers is preserved.
# A symlink is replaced by a real file first, so nothing is ever written through it.
sync_guidelines() {
    local source_file="$1"
    local target_file="$2"
    local name="$3"
    local parent repo_dir current updated

    parent="$(cd "$(dirname "$target_file")" 2>/dev/null && pwd -P)"
    repo_dir="$(cd "$DOTFILES_DIR" && pwd -P)"
    case "$parent/" in
        "$repo_dir"/*) log_warn "$name lives inside the repository; skipped."; return ;;
    esac
    if [ -d "$target_file" ]; then
        log_warn "$name is a directory; skipped."
        return
    fi

    current="$(mktemp)" && updated="$(mktemp)" || return
    # A link to the repository file holds nothing of its own, and neither does a plain copy of it.
    if [ -e "$target_file" ] && ! { [ -L "$target_file" ] && [ "$target_file" -ef "$source_file" ]; }; then
        cat "$target_file" > "$current"
        [ "$(tr -d '\r' < "$current")" = "$(tr -d '\r' < "$source_file")" ] && : > "$current"
    fi

    if ! awk -v src="$source_file" '
        function block() {
            print "<!-- akrista:start -->"
            while ((getline line < src) > 0) print line
            close(src)
            print "<!-- akrista:end -->"
        }
        { marker = $0; sub(/\r$/, "", marker) }
        marker == "<!-- akrista:start -->" { if (seen++) bad = 1; inside = 1; block(); next }
        marker == "<!-- akrista:end -->" { if (!inside) bad = 1; inside = 0; next }
        !inside { print }
        END {
            if (inside || bad) exit 1
            if (!seen) { if (NR) print ""; block() }
        }
    ' "$current" > "$updated"; then
        log_warn "$name has unbalanced akrista markers; left untouched."
    elif [ ! -L "$target_file" ] && cmp -s "$updated" "$target_file"; then
        log_success "$name guidelines are up to date."
    elif [ "$DRY_RUN" = true ]; then
        log_info "Would update the guidelines block in $target_file"
    else
        mkdir -p "$(dirname "$target_file")"
        if [ -L "$target_file" ]; then
            rm -f "$target_file"
        elif [ -f "$target_file" ]; then
            cp -p "$target_file" "$target_file.bak-$(date +%Y%m%d%H%M%S)"
        fi
        cat "$updated" > "$target_file"
        log_success "Updated the guidelines block in $name."
    fi
    rm -f "$current" "$updated"
}

pkg_is_installed() {
    if [ "$PACKAGER" = "pkg" ] || [ "$PACKAGER" = "apt" ]; then
        dpkg -s "$1" &> /dev/null
    elif [ "$PACKAGER" = "dnf" ]; then
        rpm -q "$1" &> /dev/null || command -v "$1" &> /dev/null
    else
        command -v "$1" &> /dev/null
    fi
}

log_info "Verifying system requirements..."

# A dry run installs nothing and needs neither sudo nor the network.
if [ "$DRY_RUN" = false ]; then

if [ "$PACKAGER" = "unknown" ] && want packages; then
    log_error "Unsupported OS/Environment ($OS) or package manager."
    log_error "This script requires one of: pkg, apt, dnf, pacman, apk."
    exit 1
fi

if [ "$PACKAGER" != "pkg" ] && { want packages || want system || want ssh-login; }; then
    if [ "$EUID" -eq 0 ] || [ "$(id -u)" -eq 0 ]; then
        if [ "$PACKAGER" = "apt" ]; then
            show_sudo_debian_remediation_message "root"
        else
            log_error "Running dotfiles setup as root is not supported."
        fi
        exit 1
    fi

    if ! command -v sudo &> /dev/null; then
        if [ "$PACKAGER" = "apt" ]; then
            show_sudo_debian_remediation_message "no_sudo"
        else
            log_error "Error: 'sudo' command not found."
        fi
        exit 1
    fi

    if ! has_sudo_privileges; then
        if [ "$PACKAGER" = "apt" ]; then
            show_sudo_debian_remediation_message "no_privileges"
        else
            log_error "Error: User '$USER' does not have sudo privileges."
        fi
        exit 1
    fi
fi

log_info "Verifying internet connection..."
has_internet=false
if command -v curl &> /dev/null; then
    if curl -s --connect-timeout 5 https://www.google.com &>/dev/null || curl -s --connect-timeout 5 https://github.com &>/dev/null; then
        has_internet=true
    fi
elif command -v wget &> /dev/null; then
    if wget -q --spider --timeout=5 https://www.google.com &>/dev/null || wget -q --spider --timeout=5 https://github.com &>/dev/null; then
        has_internet=true
    fi
elif ping -c 1 -W 5 1.1.1.1 &>/dev/null || ping -c 1 -W 5 8.8.8.8 &>/dev/null; then
    has_internet=true
fi

if [ "$has_internet" = false ]; then
    log_error "No internet connection detected."
    exit 1
fi

log_success "Pre-installation checks passed."
fi

# ------------------------------------------------------------------------------
#  5. Modular Distribution Setup Functions (Bash)
# ------------------------------------------------------------------------------

# --- 5.1 TERMUX INSTALLER ---
install_termux_packages() {
    log_info "Starting package installation for Termux..."
    UPGRADE_MARKER="$HOME/.last_termux_upgrade"

    # 24-hour rate limit on upgrades to keep shells opening quickly
    if [ "$FORCE" = true ] || [ ! -f "$UPGRADE_MARKER" ] || [ "$(find "$UPGRADE_MARKER" -mmin +1440 2>/dev/null)" ]; then
        log_info "Updating package lists and upgrading system packages..."
        pkg upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold"
        mkdir -p "$(dirname "$UPGRADE_MARKER")"
        touch "$UPGRADE_MARKER"
    else
        log_info "Skipping pkg upgrade (last run less than 24h ago). Use --force to override."
    fi

    # Termux User Repository (TUR) and glibc repositories
    if ! pkg_is_installed tur-repo || ! pkg_is_installed root-repo || ! pkg_is_installed glibc-repo; then
        log_info "Setting up Termux User Repository (tur-repo), root-repo, and glibc-repo..."
        pkg install -y tur-repo root-repo glibc-repo
    fi

    if [ "$FORCE" = true ] && [ -t 0 ]; then
        log_info "Interactive prompt requested. Changing Termux mirror repository..."
        termux-change-repo
    fi

    log_info "Installing development suite..."
    pkg install -y proot-distro git jq curl wget neovim termux-api termux-services openssh zsh tree-sitter libllvm make ripgrep fd unzip gitui eza bat oh-my-posh tmux zig clang golang nnn fzf zoxide rust nodejs sqlite gh lua-language-server stylua dos2unix glibc-runner

    # Verify key utilities are functional and repair dependencies if broken
    if ! curl --version &>/dev/null || ! git --version &>/dev/null; then
        log_warn "Detected broken library links in curl/git. Running dependency self-repair..."
        pkg reinstall -y openssl git curl || apt install --reinstall -y openssl git curl
    fi

    # Bootstraps SSHD & background daemons via termux-services
    if pkg_is_installed termux-services; then
        log_info "Bootstrapping termux-services environment..."
        if [ -f "$PREFIX/etc/profile.d/start-services.sh" ]; then
            . "$PREFIX/etc/profile.d/start-services.sh" 2>/dev/null
        fi

        if command -v sv-enable &> /dev/null; then
            [ -d "$PREFIX/var/service/sshd" ] || { log_info "Enabling sshd service..."; sv-enable sshd || log_warn "Could not enable sshd automatically. It will be enabled when you restart your terminal."; }
            [ -d "$PREFIX/var/service/ssh-agent" ] || { log_info "Enabling ssh-agent service..."; sv-enable ssh-agent || log_warn "Could not enable ssh-agent automatically."; }
        else
            log_warn "sv-enable command not found."
        fi
    fi

    if [ ! -d "$HOME/storage" ]; then
        log_info "Setting up Termux storage access..."
        termux-setup-storage
    fi
}

install_debian_ubuntu_packages() {
    log_info "Starting package installation for Debian/Ubuntu..."

    if pkg_is_installed neovim; then
        log_warn "Removing distro Neovim to prevent collisions with official release..."
        sudo apt-get remove -y neovim
    fi

    if [ -f /etc/os-release ]; then
        . /etc/os-release
        if [ "$ID" = "debian" ] && [ "${VERSION_ID:-0}" -le 12 ]; then
            log_warn "Debian $VERSION_ID ($VERSION_CODENAME) detected."
            log_warn "Several modern developer packages (eza, fastfetch, tree-sitter, scrcpy) are not available in Debian 12 apt repositories."
            log_warn "Upgrading to Debian 13 (Trixie)+ is recommended for full native package management."
        fi
    fi

    if [ "$ID" = "debian" ] && [ -f /etc/apt/sources.list ]; then
        log_info "Enabling contrib repository in apt sources..."
        sudo sed -i 's/^deb \(.*\) main$/deb \1 main contrib non-free-firmware/' /etc/apt/sources.list
        sudo sed -i 's/^deb-src \(.*\) main$/deb-src \1 main contrib non-free-firmware/' /etc/apt/sources.list
    fi

    log_info "Updating system package lists and upgrading packages..."
    sudo apt update -y && sudo apt upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold"

    log_info "Installing development dependencies and CLI tools..."
    local dev_pkgs=(make gcc ripgrep fd-find git xclip wl-clipboard curl wget unzip zip tar rsync jq socat lsof p7zip-full gnupg mosh axel zsh ssh bat sqlite3 zoxide fzf nnn clang tmux locales dos2unix btop adb)
    if ! sudo apt install -y "${dev_pkgs[@]}"; then
        log_warn "Batch install failed. Installing packages one by one..."
        for pkg in "${dev_pkgs[@]}"; do
            sudo apt install -y "$pkg" || log_warn "Could not install $pkg."
        done
    fi

    for opt_pkg in tree-sitter-cli fastfetch scrcpy alacritty nala eza; do
        sudo apt install -y "$opt_pkg" 2>/dev/null || true
    done

    log_info "Configuring UTF-8 locales..."
    if ! grep -q "^en_US.UTF-8 UTF-8" /etc/locale.gen; then
        echo "en_US.UTF-8 UTF-8" | sudo tee -a /etc/locale.gen
        sudo locale-gen en_US.UTF-8
    fi
    sudo update-locale LANG=en_US.UTF-8

    if [ "$FORCE" = true ] || ! command -v nvim &> /dev/null; then
        log_info "Installing official Neovim build..."
        ARCH=$(uname -m)
        case "$ARCH" in
            x86_64) NVIM_ARCH="x86_64" ;;
            aarch64|arm64) NVIM_ARCH="arm64" ;;
            *)
                log_warn "Unsupported architecture for official Neovim build: $ARCH. Falling back to apt."
                sudo apt install -y neovim
                NVIM_ARCH="unknown"
                ;;
        esac

        if [ "$NVIM_ARCH" != "unknown" ]; then
            TEMP_DIR=$(mktemp -d)
            (
                cd "$TEMP_DIR" || exit 1
                NVIM_TAR="nvim-linux-$NVIM_ARCH.tar.gz"
                log_info "Downloading $NVIM_TAR..."
                curl -LO "https://github.com/neovim/neovim/releases/latest/download/$NVIM_TAR"
                sudo rm -rf "/opt/nvim-linux-$NVIM_ARCH"
                sudo mkdir -p "/opt/nvim-linux-$NVIM_ARCH"
                sudo tar -C /opt -xzf "$NVIM_TAR"
                sudo chmod -R a+rX "/opt/nvim-linux-$NVIM_ARCH"
                sudo ln -sf "/opt/nvim-linux-$NVIM_ARCH/bin/nvim" /usr/local/bin/nvim
            )
            rm -rf "$TEMP_DIR"
            log_success "Neovim installation completed."
        fi
    else
        log_info "Neovim is already installed."
    fi

    if ! command -v pacstall &> /dev/null; then
        log_info "Installing Pacstall..."
        sudo bash -c "$(curl -fsSL https://pacstall.dev/q/install)"
    else
        log_info "Pacstall is already installed."
    fi

    if ! command -v gh &> /dev/null; then
        log_info "Installing GitHub CLI..."
        sudo mkdir -p -m 755 /etc/apt/keyrings
        out=$(mktemp) && wget -nv -O$out https://cli.github.com/packages/githubcli-archive-keyring.gpg
        cat "$out" | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
        sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
        sudo mkdir -p -m 755 /etc/apt/sources.list.d
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
        sudo apt update
        sudo apt install gh -y
        rm -f "$out"
        log_success "GitHub CLI installed."
    else
        log_info "GitHub CLI (gh) is already installed."
    fi
}

install_fedora_packages() {
    log_info "Starting package installation for Fedora..."

    if pkg_is_installed neovim; then
        log_warn "Removing distro Neovim to prevent collisions with official release..."
        sudo dnf remove -y neovim
    fi

    log_info "Updating system package lists and upgrading packages..."
    sudo dnf update -y

    log_info "Installing development dependencies and CLI tools..."
    sudo dnf install -y make gcc ripgrep fd-find tree-sitter-cli git xclip wl-clipboard curl wget unzip zip tar rsync jq socat lsof p7zip p7zip-plugins gnupg2 mosh axel zsh openssh-clients eza bat sqlite zoxide fzf nnn clang tmux dos2unix btop alacritty fastfetch android-tools scrcpy gh

    log_info "Configuring UTF-8 locales..."
    if ! grep -q "^en_US.UTF-8 UTF-8" /etc/locale.gen 2>/dev/null; then
        if [ -f /etc/locale.gen ]; then
            echo "en_US.UTF-8 UTF-8" | sudo tee -a /etc/locale.gen
            sudo locale-gen en_US.UTF-8 2>/dev/null || true
        fi
    fi
    sudo localectl set-locale LANG=en_US.UTF-8 2>/dev/null || sudo update-locale LANG=en_US.UTF-8 2>/dev/null || true

    if [ "$FORCE" = true ] || ! command -v nvim &> /dev/null; then
        log_info "Installing official Neovim build..."
        ARCH=$(uname -m)
        case "$ARCH" in
            x86_64) NVIM_ARCH="x86_64" ;;
            aarch64|arm64) NVIM_ARCH="arm64" ;;
            *)
                log_warn "Unsupported architecture for official Neovim build: $ARCH. Falling back to dnf."
                sudo dnf install -y neovim
                NVIM_ARCH="unknown"
                ;;
        esac

        if [ "$NVIM_ARCH" != "unknown" ]; then
            TEMP_DIR=$(mktemp -d)
            (
                cd "$TEMP_DIR" || exit 1
                NVIM_TAR="nvim-linux-$NVIM_ARCH.tar.gz"
                log_info "Downloading $NVIM_TAR..."
                curl -LO "https://github.com/neovim/neovim/releases/latest/download/$NVIM_TAR"
                sudo rm -rf "/opt/nvim-linux-$NVIM_ARCH"
                sudo mkdir -p "/opt/nvim-linux-$NVIM_ARCH"
                sudo tar -C /opt -xzf "$NVIM_TAR"
                sudo chmod -R a+rX "/opt/nvim-linux-$NVIM_ARCH"
                sudo ln -sf "/opt/nvim-linux-$NVIM_ARCH/bin/nvim" /usr/local/bin/nvim
            )
            rm -rf "$TEMP_DIR"
            log_success "Neovim installation completed."
        fi
    else
        log_info "Neovim is already installed."
    fi
}

install_arch_packages() {
    log_info "Starting package installation for Arch Linux..."
    log_warn "Arch Linux package list configuration placeholder."
}

install_alpine_packages() {
    log_info "Starting package installation for Alpine..."
    log_warn "Alpine package list configuration placeholder."
}

deploy_system_configs() {
    if want system && [ -f "$DOTFILES_DIR/config/docker/daemon.json" ]; then
        if command -v docker &> /dev/null || [ -d "/etc/docker" ]; then
            if [ -e /etc/docker/daemon.json ]; then
                log_success "Docker daemon.json already exists; left untouched."
            elif [ "$DRY_RUN" = true ]; then
                log_info "Would create /etc/docker/daemon.json"
            else
                log_info "Configuring Docker daemon..."
                sudo mkdir -p /etc/docker
                sudo cp "$DOTFILES_DIR/config/docker/daemon.json" /etc/docker/daemon.json
                log_success "Docker daemon.json configured."
            fi
        fi
    fi

    if want ssh-login && [ -f "$DOTFILES_DIR/config/sshd/99-hardening.conf" ]; then
        if ! grep -qE '^[^#]*(ssh-|ecdsa-|sk-)' "$HOME/.ssh/authorized_keys" 2>/dev/null; then
            # The hardening disables password logins: without a key it would lock you out.
            log_warn "No public key in ~/.ssh/authorized_keys. Skipping SSHD hardening; add your key and run the installer again."
        elif [ "$DRY_RUN" = true ]; then
            log_info "Would write /etc/ssh/sshd_config.d/99-hardening.conf"
        elif [ -d "/etc/ssh/sshd_config.d" ] || command -v sshd &> /dev/null; then
            log_info "Deploying SSHD hardening configuration..."
            sudo mkdir -p /etc/ssh/sshd_config.d
            sudo cp "$DOTFILES_DIR/config/sshd/99-hardening.conf" /etc/ssh/sshd_config.d/99-hardening.conf
            sudo chmod 644 /etc/ssh/sshd_config.d/99-hardening.conf

            if sudo sshd -t 2>/dev/null; then
                log_success "SSHD configuration validated."
                if systemctl is-active --quiet ssh 2>/dev/null; then
                    sudo systemctl reload ssh 2>/dev/null || true
                elif systemctl is-active --quiet sshd 2>/dev/null; then
                    sudo systemctl reload sshd 2>/dev/null || true
                fi
            else
                log_warn "SSHD configuration test failed. Reverting..."
                sudo rm -f /etc/ssh/sshd_config.d/99-hardening.conf
            fi
        fi
    fi

    if want system && [ -f "$DOTFILES_DIR/config/environment.d/10-path.conf" ]; then
        if [ -d "/etc/environment.d" ] && [ "$DRY_RUN" = true ]; then
            log_info "Would link /etc/environment.d/10-path.conf"
        elif [ -d "/etc/environment.d" ]; then
            log_info "Deploying system-wide environment.d configuration..."
            sudo ln -sf "$DOTFILES_DIR/config/environment.d/10-path.conf" /etc/environment.d/10-path.conf
            log_success "System-wide environment.d 10-path.conf configured."
        fi
    fi
}

if want packages && [ "$DRY_RUN" = true ]; then
    log_info "Would install or update system packages, runtimes, fonts and CLI tools (not previewed)."
elif want packages; then
case "$OS" in
    "Termux")
        install_termux_packages
        ;;
    "Debian/Ubuntu")
        install_debian_ubuntu_packages
        ;;
    "Fedora")
        install_fedora_packages
        ;;
    "Arch Linux")
        install_arch_packages
        ;;
    "Alpine")
        install_alpine_packages
        ;;
    *)
        log_warn "Environment '$OS' matches no built-in installers. Skipping package install."
        ;;
esac
fi

# Workspaces
log_info "Configuring workspaces..."
NVIM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

if ! want shell; then
    :
elif [ "$DRY_RUN" = true ]; then
    log_info "Would clone or pull $NVIM_CONFIG_DIR"
elif [ -d "$NVIM_CONFIG_DIR/.git" ]; then
    log_info "Neovim configuration exists at $NVIM_CONFIG_DIR. Pulling updates..."
    git -C "$NVIM_CONFIG_DIR" pull
else
    log_info "Cloning Neovim configuration..."
    if [ -d "$NVIM_CONFIG_DIR" ]; then
        log_warn "$NVIM_CONFIG_DIR exists but is not a git repository. Backing up..."
        rm -rf "${NVIM_CONFIG_DIR}.bak"
        mv "$NVIM_CONFIG_DIR" "${NVIM_CONFIG_DIR}.bak"
    fi
    git clone -b akrista https://github.com/akrista/nvim "$NVIM_CONFIG_DIR"
fi

if [ "$DRY_RUN" = true ]; then
    [ -d "$DOTFILES_DIR" ] || { log_error "Dry run needs an existing checkout at $DOTFILES_DIR."; exit 1; }
elif [ -d "$DOTFILES_DIR/.git" ]; then
    log_info ".akrista repository exists at $DOTFILES_DIR. Pulling updates..."
    git -C "$DOTFILES_DIR" pull
else
    log_info "Cloning .akrista repository..."
    if [ -d "$DOTFILES_DIR" ]; then
        log_warn "$DOTFILES_DIR exists but is not a git repository. Backing up..."
        rm -rf "${DOTFILES_DIR}.bak"
        mv "$DOTFILES_DIR" "${DOTFILES_DIR}.bak"
    fi
    git clone https://github.com/akrista/.akrista "$DOTFILES_DIR"
fi
[ "$DRY_RUN" = false ] && [ -d "$DOTFILES_DIR" ] && touch "$DOTFILES_DIR/.last_update_check" 2>/dev/null

if { want system || want ssh-login; } && { [ "$OS" = "Debian/Ubuntu" ] || [ "$OS" = "Fedora" ]; }; then
    deploy_system_configs
fi

FIREFOX_DIR="$HOME/.local/share/firefox-mod"
if ! want firefox; then
    :
elif [ "$DRY_RUN" = true ]; then
    log_info "Would clone or pull $FIREFOX_DIR"
elif [ -d "$FIREFOX_DIR/.git" ]; then
    log_info ".firefox repository exists at $FIREFOX_DIR. Pulling updates..."
    git -C "$FIREFOX_DIR" pull
else
    log_info "Cloning .firefox repository..."
    if [ -d "$FIREFOX_DIR" ]; then
        log_warn "$FIREFOX_DIR exists but is not a git repository. Backing up..."
        rm -rf "${FIREFOX_DIR}.bak"
        mv "$FIREFOX_DIR" "${FIREFOX_DIR}.bak"
    fi
    mkdir -p "$(dirname "$FIREFOX_DIR")"
    git clone -b akrista https://github.com/akrista/.firefox "$FIREFOX_DIR"
fi

# Deploy the Firefox Mod Blur customization into whichever profile Firefox
# actually launches into (the profiles.ini [Install...] Default= entry),
# not a hardcoded profile hash.
FF_PROFILES_INI="$HOME/.mozilla/firefox/profiles.ini"
if ! want firefox; then
    :
elif [ -d "$FIREFOX_DIR" ] && [ -f "$FF_PROFILES_INI" ]; then
    FF_INSTALL_REL=$(awk -F= '/^\[Install/{flag=1; next} /^\[/{flag=0} flag && /^Default=/{print $2; exit}' "$FF_PROFILES_INI")
    if [ -n "$FF_INSTALL_REL" ]; then
        FF_PROFILE_DIR="$HOME/.mozilla/firefox/$FF_INSTALL_REL"
        link_file "$FIREFOX_DIR/user.js" "$FF_PROFILE_DIR/user.js" "Firefox user.js"
        for item in "$FIREFOX_DIR"/*; do
            base="$(basename "$item")"
            case "$base" in
                "EXTRA MODS"|README.md|user.js) continue ;;
            esac
            link_file "$item" "$FF_PROFILE_DIR/chrome/$base" "Firefox chrome/$base"
        done
    else
        log_warn "Could not determine the active Firefox profile from $FF_PROFILES_INI. Skipping Firefox customization."
    fi
else
    log_warn "No Firefox profile found. Skipping Firefox customization."
fi

# Environment-specific configuration
if want shell && [ "$OS" = "Termux" ]; then
    log_info "Configuring Termux..."
    link_file "$DOTFILES_DIR/config/termux/termux.properties" "$HOME/.termux/termux.properties" "termux.properties"
fi

# Everything from here to the package cleanup installs or updates tools.
if want packages && [ "$DRY_RUN" = false ]; then

if [ "$OS" = "Termux" ]; then
    mkdir -p "$HOME/.termux"
    if [ ! -f "$HOME/.termux/font.ttf" ]; then
        log_info "Downloading MesloLGS NF Regular font..."
        curl -fsSL -o "$HOME/.termux/font.ttf" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Regular.ttf"
    else
        log_success "MesloLGS NF Regular font is already installed."
    fi

    log_info "Reloading Termux settings..."
    termux-reload-settings
elif [ "$IS_PROOT_DISTRO" = true ]; then
    echo ""
    echo -e "${YELLOW}PROOT-DISTRO DETECTED${NC}"
    echo "To configure fonts and terminal settings in Termux, run the installer outside the container:"
    echo "curl -fsSL https://github.com/akrista/.akrista/raw/master/install.ps1 | bash"
    echo ""
else
    MESLO_FONT_DIR="$HOME/.local/share/fonts/MesloLGS NF"
    if [ ! -f "$MESLO_FONT_DIR/MesloLGS NF Regular.ttf" ]; then
        log_info "Downloading MesloLGS NF fonts..."
        mkdir -p "$MESLO_FONT_DIR"
        curl -fsSL -o "$MESLO_FONT_DIR/MesloLGS NF Regular.ttf" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Regular.ttf"
        curl -fsSL -o "$MESLO_FONT_DIR/MesloLGS NF Bold.ttf" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Bold.ttf"
        curl -fsSL -o "$MESLO_FONT_DIR/MesloLGS NF Italic.ttf" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Italic.ttf"
        curl -fsSL -o "$MESLO_FONT_DIR/MesloLGS NF Bold Italic.ttf" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Bold%20Italic.ttf"
        command -v fc-cache &> /dev/null && fc-cache -f "$MESLO_FONT_DIR"
        log_success "MesloLGS NF fonts installed."
    else
        log_success "MesloLGS NF fonts are already installed."
    fi
fi

if [ "$OS" != "Termux" ]; then
    log_info "Setting up runtime engines..."

    # Bun
    if command -v bun &> /dev/null; then
        log_info "Checking for Bun updates..."
        bun upgrade
    elif [ -d "$HOME/.bun" ]; then
        export BUN_INSTALL="$HOME/.bun"
        export PATH="$BUN_INSTALL/bin:$PATH"
        if command -v bun &> /dev/null; then
            log_info "Checking for Bun updates..."
            bun upgrade
        fi
    else
        log_info "Installing Bun..."
        curl -fsSL https://bun.sh/install | bash
    fi

    # fnm
    if ! command -v fnm &> /dev/null && [ ! -d "$HOME/.local/share/fnm" ]; then
        log_info "Installing fnm..."
        curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell
    else
        log_success "fnm is already installed."
    fi
    export PATH="$HOME/.local/share/fnm:$PATH"
    if command -v fnm &> /dev/null; then
        eval "$(fnm env)"
        log_info "Configuring Node.js LTS via fnm..."
        fnm install --lts
        fnm default lts-latest
    fi

    # uv
    if ! command -v uv &> /dev/null && [ ! -f "$HOME/.local/bin/uv" ]; then
        log_info "Installing uv..."
        curl -fsSL https://astral.sh/uv/install.sh | sh
    elif command -v uv &> /dev/null; then
        log_info "Checking for uv updates..."
        uv self update 2>/dev/null || true
    fi

    # mise
    if ! command -v mise &> /dev/null && [ ! -f "$HOME/.local/bin/mise" ]; then
        log_info "Installing mise..."
        curl -fsSL https://mise.run | sh
    elif command -v mise &> /dev/null || [ -x "$HOME/.local/bin/mise" ]; then
        log_info "Checking for mise updates..."
        MISE_BIN="$(command -v mise 2>/dev/null || echo "$HOME/.local/bin/mise")"
        "$MISE_BIN" self-update -y 2>/dev/null || true
    fi
    MISE_BIN="$(command -v mise 2>/dev/null || echo "$HOME/.local/bin/mise")"
    if [ -x "$MISE_BIN" ]; then
        log_info "Installing tools declared in the mise config..."
        "$MISE_BIN" install -y || log_warn "Some mise tools could not be installed."
    fi

    # GitHub Copilot CLI
    if command -v copilot &> /dev/null; then
        log_success "GitHub Copilot CLI is already installed."
    else
        log_info "Installing GitHub Copilot CLI..."
        curl -fsSL https://gh.io/copilot-install | bash
    fi

    if command -v copilot &> /dev/null; then
        mkdir -p "$HOME/.zsh/completions" "$HOME/.local/share/bash-completion/completions"
        copilot completion zsh > "$HOME/.zsh/completions/_copilot"
        copilot completion bash > "$HOME/.local/share/bash-completion/completions/copilot"
    fi

    # Tmux Pack (tpack / lightweight TPM)
    if [ -d "$HOME/.tmux/plugins/tpm" ]; then
        log_info "Updating tpack (TPM compatible)..."
        git -C "$HOME/.tmux/plugins/tpm" pull -q
    else
        log_info "Installing tpack (TPM compatible)..."
        git clone -q https://github.com/tmuxpack/tpack "$HOME/.tmux/plugins/tpm"
    fi

    # Refresh the compiled tpack binary as well as the checkout. The binary is
    # released separately, so git pull alone can leave an older self-updater.
    if [ -f "$HOME/.tmux/plugins/tpm/lib/download_binary.sh" ]; then
        source "$HOME/.tmux/plugins/tpm/lib/download_binary.sh"
        _download_tpack "$HOME/.tmux/plugins/tpm" \
            || log_warn "Could not download the latest tpack binary."
    fi

    # Rust
    if command -v rustup &> /dev/null; then
        log_info "Checking for Rust updates..."
        rustup update
    else
        log_info "Installing Rustup..."
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    fi

    # Cargo binaries
    if [ "$OS" = "Debian/Ubuntu" ] || [ "$OS" = "Fedora" ]; then
        if [ -f "$HOME/.cargo/env" ]; then
            . "$HOME/.cargo/env"
        fi

        if ! command -v gitui &> /dev/null; then
            log_info "Installing gitui..."
            cargo install gitui --locked
            log_success "gitui installed."
        else
            log_success "gitui is already installed."
        fi

        if ! command -v oxker &> /dev/null; then
            log_info "Installing oxker..."
            cargo install oxker --locked
            log_success "oxker installed."
        else
            log_success "oxker is already installed."
        fi

        if ! command -v eza &> /dev/null; then
            log_info "Installing eza via Cargo..."
            cargo install eza --locked
            log_success "eza installed."
        else
            log_success "eza is already installed."
        fi

        if ! command -v systemctl-tui &> /dev/null; then
            log_info "Installing systemctl-tui..."
            cargo install systemctl-tui --locked
            log_success "systemctl-tui installed."
        else
            log_success "systemctl-tui is already installed."
        fi

        if ! command -v tree-sitter &> /dev/null; then
            if command -v bun &> /dev/null; then
                log_info "Installing tree-sitter-cli via Bun..."
                bun add -g tree-sitter-cli
            fi
        fi
    fi

    # Homebrew
    if ! command -v brew &> /dev/null && [ ! -d "/home/linuxbrew/.linuxbrew" ]; then
        log_info "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    else
        log_success "Homebrew is already installed."
    fi
fi

# Shell configuration and plugins
log_info "Bootstrapping Oh My Zsh and plugins..."

if [ -d "$HOME/.oh-my-zsh" ]; then
    log_success "Oh My Zsh is already installed."
    log_info "Updating Oh My Zsh..."
    if command -v zsh &> /dev/null; then
        zsh -c "export ZSH=\"\$HOME/.oh-my-zsh\"; \$ZSH/tools/upgrade.sh"
    fi
else
    log_info "Installing Oh My Zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended < /dev/null
fi

mkdir -p "$HOME/.zsh"
if [ -d "$HOME/.zsh/zsh-autosuggestions" ]; then
    log_info "Updating zsh-autosuggestions..."
    git -C "$HOME/.zsh/zsh-autosuggestions" pull -q
else
    log_info "Installing zsh-autosuggestions..."
    git clone -q https://github.com/zsh-users/zsh-autosuggestions "$HOME/.zsh/zsh-autosuggestions"
fi

if [ -d "$HOME/.zsh/zsh-syntax-highlighting" ]; then
    log_info "Updating zsh-syntax-highlighting..."
    git -C "$HOME/.zsh/zsh-syntax-highlighting" pull -q
else
    log_info "Installing zsh-syntax-highlighting..."
    git clone -q https://github.com/zsh-users/zsh-syntax-highlighting.git "$HOME/.zsh/zsh-syntax-highlighting"
fi

if [ -d "$HOME/.zsh/zsh-completions" ]; then
    log_info "Updating zsh-completions..."
    git -C "$HOME/.zsh/zsh-completions" pull -q
    rm -rf "$HOME/.zcompdump"* "$DOTFILES_DIR/config/zsh/.zcompdump"* 2>/dev/null || true
else
    log_info "Installing zsh-completions..."
    git clone -q https://github.com/zsh-users/zsh-completions.git "$HOME/.zsh/zsh-completions"
    rm -rf "$HOME/.zcompdump"* "$DOTFILES_DIR/config/zsh/.zcompdump"* 2>/dev/null || true
fi

# Secure zsh completion directories against compaudit warnings
chmod -R go-w "$HOME/.zsh" 2>/dev/null || true
if [ -d "$HOME/.local/share/zsh" ]; then
    chmod -R go-w "$HOME/.local/share/zsh" 2>/dev/null || true
fi

# Oh My Posh
if command -v oh-my-posh &> /dev/null; then
    log_info "Checking for Oh My Posh updates..."
    oh-my-posh upgrade 2>/dev/null || log_warn "Oh My Posh upgrade check failed."
else
    log_info "Installing Oh My Posh..."
    curl -s https://ohmyposh.dev/install.sh | bash -s
fi

# CLI agents and global packages
log_info "Configuring CLI agents..."

supports_agy=false
if [ "$OS" != "Termux" ] && [ "$(uname -m)" = "x86_64" ] && grep -q -E "avx|avx2" /proc/cpuinfo 2>/dev/null; then
    supports_agy=true
fi

if [ "$supports_agy" = true ]; then
    if [ ! -f "$HOME/.local/bin/agy" ]; then
        log_info "Installing Antigravity CLI (agy)..."
        curl -fsSL https://antigravity.google/cli/install.sh | bash
        log_success "Antigravity CLI installed."
    else
        log_info "Antigravity CLI (agy) is already installed."
    fi
fi

if [ "$OS" != "Termux" ]; then
    if command -v claude &> /dev/null; then
        log_info "Claude Code is already installed."
    else
        log_info "Installing Claude Code..."
        curl -fsSL https://claude.ai/install.sh | bash
        log_success "Claude Code installed."
    fi
fi

if [ "$OS" != "Termux" ]; then
    if [ ! -f "$HOME/.opencode/bin/opencode" ]; then
        log_info "Installing OpenCode..."
        curl -fsSL https://opencode.ai/install | bash
        log_success "OpenCode installed."
    else
        log_info "OpenCode is already installed."
    fi
fi

if command -v bun &> /dev/null; then
    if ! command -v pi &> /dev/null; then
        log_info "Installing Pi coding agent via Bun..."
        bun add -g @earendil-works/pi-coding-agent
        log_success "Pi coding agent installed."
    else
        log_info "Updating Pi coding agent via Bun..."
        bun update -g @earendil-works/pi-coding-agent
        log_success "Pi coding agent updated."
    fi
elif command -v npm &> /dev/null; then
    if ! command -v pi &> /dev/null; then
        log_info "Installing Pi coding agent via npm..."
        npm i -g --ignore-scripts @earendil-works/pi-coding-agent
        log_success "Pi coding agent installed."
    else
        log_info "Updating Pi coding agent via npm..."
        npm update -g @earendil-works/pi-coding-agent
        log_success "Pi coding agent updated."
    fi
else
    log_warn "Neither bun nor npm found. Skipping global packages."
fi

# Spec workflow (OpenSpec) and changelogs (git-cliff); only when missing.
if [ "$OS" != "Termux" ]; then
    for pair in openspec=@fission-ai/openspec git-cliff=git-cliff; do
        cmd="${pair%%=*}"
        pkg="${pair#*=}"
        if command -v "$cmd" &> /dev/null; then
            log_info "$cmd is already installed."
        elif command -v bun &> /dev/null; then
            bun add -g "$pkg" || log_warn "Could not install $cmd."
        elif command -v npm &> /dev/null; then
            npm i -g "$pkg" || log_warn "Could not install $cmd."
        else
            log_warn "Neither bun nor npm found. Skipping $cmd."
        fi
    done
fi

if [ "$OS" != "Termux" ]; then
    GROK_BIN=""
    if command -v grok &> /dev/null; then
        GROK_BIN="$(command -v grok)"
    elif [ -x "$HOME/.grok/bin/grok" ]; then
        GROK_BIN="$HOME/.grok/bin/grok"
    elif [ -x "$HOME/.local/bin/grok" ]; then
        GROK_BIN="$HOME/.local/bin/grok"
    fi

    if [ -n "$GROK_BIN" ]; then
        log_info "Grok is already installed."
        "$GROK_BIN" update 2>/dev/null || true
    else
        log_info "Installing Grok..."
        curl -fsSL https://x.ai/cli/install.sh | bash
        log_success "Grok installed."
    fi

    if [ -f "$HOME/.cargo/env" ]; then
        . "$HOME/.cargo/env"
    fi

    # maga's own installer fetches the prebuilt release; if already installed it runs `maga --update`.
    log_info "Installing/updating maga..."
    MAGA_INSTALL_ARGS=""
    [ "$FORCE" = true ] && MAGA_INSTALL_ARGS="--force"
    if curl -fsSL https://raw.githubusercontent.com/akrista/maga/master/install.ps1 | bash -s -- $MAGA_INSTALL_ARGS; then
        log_success "maga is up to date."
    else
        log_warn "maga installation failed."
    fi
fi

# Post-installation package cleanup
if [ "$PACKAGER" = "pkg" ]; then
    log_info "Cleaning up Termux packages..."
    pkg autoclean -y
    pkg clean
elif [ "$PACKAGER" = "apt" ]; then
    log_info "Cleaning up Debian/Ubuntu packages..."
    sudo apt-get autoremove -y
    sudo apt-get autoclean -y
    sudo apt-get clean
elif [ "$PACKAGER" = "dnf" ]; then
    log_info "Cleaning up Fedora packages..."
    sudo dnf autoremove -y
    sudo dnf clean all
fi

fi

# Symlink dotfiles
log_info "Applying configuration files..."
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

if want shell; then
    link_file "$DOTFILES_DIR/config/zsh/.zshrc" "$HOME/.zshrc" ".zshrc"
    link_file "$DOTFILES_DIR/config/bash/.bashrc" "$HOME/.bashrc" ".bashrc"
    link_file "$DOTFILES_DIR/config/git/.gitconfig" "$HOME/.gitconfig" ".gitconfig"
    link_file "$DOTFILES_DIR/config/sqlite/.sqliterc" "$HOME/.sqliterc" ".sqliterc"
    link_file "$DOTFILES_DIR/config/tmux/.tmux.conf" "$HOME/.tmux.conf" ".tmux.conf"
    link_file "$DOTFILES_DIR/config/alacritty/alacritty.toml" "$CONFIG_HOME/alacritty/alacritty.toml" "alacritty.toml"
    link_file "$DOTFILES_DIR/config/zellij/config.kdl" "$CONFIG_HOME/zellij/config.kdl" "zellij config.kdl"
    link_file "$DOTFILES_DIR/config/mise/config.toml" "$CONFIG_HOME/mise/config.toml" "mise config.toml"
    merge_json_base "$DOTFILES_DIR/config/zed/settings.base.json" "$CONFIG_HOME/zed/settings.json" "zed settings.json"
    link_file "$DOTFILES_DIR/config/zed/keymap.json" "$CONFIG_HOME/zed/keymap.json" "zed keymap.json"
    link_file "$DOTFILES_DIR/config/environment.d/10-path.conf" "$CONFIG_HOME/environment.d/10-path.conf" "environment.d 10-path.conf"
fi

if want system; then
    OXKER_CONFIG_FILE="$CONFIG_HOME/oxker/config.toml"
    if [ -e "$OXKER_CONFIG_FILE" ]; then
        log_success "oxker config already exists at $OXKER_CONFIG_FILE; left untouched."
    elif [ "$DRY_RUN" = true ]; then
        log_info "Would create $OXKER_CONFIG_FILE"
    else
        OXKER_BACKEND="docker"
        if [ -t 0 ]; then
            echo ""
            read -rp "Configure oxker for Podman instead of Docker? [y/N] " oxker_ans
            [[ "$oxker_ans" =~ ^[Yy]$ ]] && OXKER_BACKEND="podman"
        fi

        if [ "$OXKER_BACKEND" = "podman" ]; then
            log_info "Configuring oxker for Podman (uid $(id -u))..."
            mkdir -p "$(dirname "$OXKER_CONFIG_FILE")"
            rm -f "$OXKER_CONFIG_FILE"
            sed "s/__OXKER_UID__/$(id -u)/" "$DOTFILES_DIR/config/oxker/config.podman.toml" > "$OXKER_CONFIG_FILE"
            if command -v podman &> /dev/null && ! systemctl --user is-active --quiet podman.socket; then
                log_info "Enabling podman.socket (user) for oxker..."
                systemctl --user enable --now podman.socket
            fi
            log_success "oxker configured for Podman."
        else
            link_file "$DOTFILES_DIR/config/oxker/config.docker.toml" "$OXKER_CONFIG_FILE" "oxker config.toml (docker)"
        fi
    fi
    link_file "$DOTFILES_DIR/config/containers/containers.conf" "$CONFIG_HOME/containers/containers.conf" "containers.conf"
fi

if want agents; then
    merge_json_base "$DOTFILES_DIR/slop/claude/settings.base.json" "$HOME/.claude/settings.json" "claude settings.json"

    link_file "$DOTFILES_DIR/slop/maga/settings.toml" "$CONFIG_HOME/maga/settings.toml" "maga settings.toml"
    link_file "$DOTFILES_DIR/slop/maga/skills.toml" "$CONFIG_HOME/maga/skills.toml" "maga skills.toml"

    OPENCODE_CONFIG_DIR="$CONFIG_HOME/opencode"
    OPENCODE_CONFIG_FILE="$OPENCODE_CONFIG_DIR/opencode.json"
    [ ! -e "$OPENCODE_CONFIG_FILE" ] && [ -e "${OPENCODE_CONFIG_FILE}c" ] && OPENCODE_CONFIG_FILE="${OPENCODE_CONFIG_FILE}c"
    merge_json_base "$DOTFILES_DIR/slop/opencode/opencode.base.json" "$OPENCODE_CONFIG_FILE" "opencode opencode.json"
    merge_json_base "$DOTFILES_DIR/slop/opencode/cli.base.json" "$OPENCODE_CONFIG_DIR/cli.json" "opencode cli.json"
    remove_retired_link "$OPENCODE_CONFIG_DIR/tui.json" "$DOTFILES_DIR/slop/opencode/tui.json"
    link_file "$DOTFILES_DIR/slop/opencode/themes" "$OPENCODE_CONFIG_DIR/themes" "opencode themes"

    AGY_CONFIG_BASE="$DOTFILES_DIR/slop/agy/config.base.json"
    merge_json_base "$AGY_CONFIG_BASE" "$HOME/.gemini/config/config.json" "antigravity config.json"
    merge_json_base "$AGY_CONFIG_BASE" "$HOME/.gemini/antigravity-cli/config.json" "antigravity-cli config.json"
fi

if want skills; then
    link_file "$DOTFILES_DIR/slop/skills-lock.json" "$HOME/skills-lock.json" "skills-lock.json"

    if [ "$DRY_RUN" = true ]; then
        log_info "Would restore agent skills with 'bunx skills experimental_install' (not previewed)."
    elif [ -f "$DOTFILES_DIR/slop/skills-lock.json" ] && command -v bunx &> /dev/null; then
        log_info "Synchronizing Agent Skills via bunx skills..."
        (cd "$HOME" && bunx -y skills experimental_install 2>/dev/null || true)
    fi

    # Expose shared ~/.agents/skills copies to Antigravity and Gemini CLI.
    GEMINI_SKILLS_DIR="$HOME/.gemini/config/skills"
    [ "$DRY_RUN" = true ] || mkdir -p "$GEMINI_SKILLS_DIR"
    if [ -d "$HOME/.agents/skills" ]; then
        for skill_path in "$HOME/.agents/skills"/*; do
            [ -d "$skill_path" ] || continue
            skill_name="$(basename "$skill_path")"
            link_file "$skill_path" "$GEMINI_SKILLS_DIR/$skill_name" "Antigravity $skill_name skill"
        done
    fi
    link_file "$GEMINI_SKILLS_DIR" "$HOME/.gemini/skills" "Gemini CLI skills directory"
fi

GUIDELINES_FILE="$DOTFILES_DIR/slop/guidelines/AGENTS.md"
if want guidelines && [ -f "$GUIDELINES_FILE" ]; then
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.claude/CLAUDE.md" "Claude Code global CLAUDE.md"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.copilot/copilot-instructions.md" "GitHub Copilot global instructions"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.copilot/AGENTS.md" "GitHub Copilot CLI global AGENTS.md"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.config/opencode/AGENTS.md" "OpenCode global AGENTS.md"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.gemini/GEMINI.md" "Antigravity (agy) global GEMINI.md"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.gemini/AGENTS.md" "Antigravity (agy) global AGENTS.md (cross-tool)"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.pi/agent/AGENTS.md" "Pi global AGENTS.md"
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.grok/AGENTS.md" "Grok CLI global AGENTS.md"
    # maga's canonical guidelines file; it compares every harness file against it.
    sync_guidelines "$GUIDELINES_FILE" "$HOME/.agents/AGENTS.md" "maga canonical AGENTS.md"
fi

if want packages && [ "$DRY_RUN" = false ]; then
    mkdir -p "$HOME/.local/bin"
    if command -v batcat &> /dev/null && [ ! -e "$HOME/.local/bin/bat" ]; then
        ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
    fi
    if command -v fdfind &> /dev/null && [ ! -e "$HOME/.local/bin/fd" ]; then
        ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
    fi

    if command -v tmux &> /dev/null && [ -d "$HOME/.tmux/plugins/tpm" ]; then
        log_info "Installing/updating tmux plugins..."
        export TMUX_PLUGIN_MANAGER_PATH="$HOME/.tmux/plugins"
        "$HOME/.tmux/plugins/tpm/bin/install_plugins" || log_warn "Could not install tmux plugins automatically."

        log_info "Fixing line endings in tmux plugins (CRLF to LF)..."
        find "$HOME/.tmux/plugins" -type f \( -name "*.tmux" -o -name "*.sh" \) -exec dos2unix {} +
    fi
fi

# Creates the machine-local file in the repository, from the one already in use when there is one.
init_repo_local() {
    local repo_file="$1"
    local live_file="$2"
    local name="${repo_file#"$DOTFILES_DIR/"}"

    [ -f "$repo_file" ] && return
    if [ "$DRY_RUN" = true ]; then
        log_info "Would create $repo_file and link $live_file to it"
        return
    fi
    if [ -f "$live_file" ] && [ ! -L "$live_file" ]; then
        log_info "Seeding $name from existing $live_file..."
        cp "$live_file" "$repo_file"
    elif [ -f "$repo_file.example" ]; then
        log_info "Initializing $name from template..."
        cp "$repo_file.example" "$repo_file"
    else
        touch "$repo_file"
    fi
    chmod 600 "$repo_file"
}

if want shell; then
    GIT_REPO_LOCAL="$DOTFILES_DIR/config/git/.gitconfig.local"
    init_repo_local "$GIT_REPO_LOCAL" "$HOME/.gitconfig.local"
    link_file "$GIT_REPO_LOCAL" "$HOME/.gitconfig.local" ".gitconfig.local"

    ENV_REPO_LOCAL="$DOTFILES_DIR/config/env/.env.local"
    init_repo_local "$ENV_REPO_LOCAL" "$HOME/.env.local"
    link_file "$ENV_REPO_LOCAL" "$HOME/.env.local" ".env.local"
fi

if want system; then
    SSH_DIR="$HOME/.ssh"
    [ "$DRY_RUN" = true ] || { mkdir -p "$SSH_DIR" && chmod 700 "$SSH_DIR"; }
    SSH_REPO_LOCAL="$DOTFILES_DIR/config/ssh/config.local"
    init_repo_local "$SSH_REPO_LOCAL" "$SSH_DIR/config.local"
    link_file "$SSH_REPO_LOCAL" "$SSH_DIR/config.local" ".ssh/config.local"

    SSH_CONFIG_FILE="$SSH_DIR/config"
    if [ -f "$SSH_CONFIG_FILE" ] && grep -qxF "Include ~/.ssh/config.local" <(tr -d '\r' < "$SSH_CONFIG_FILE"); then
        log_success "~/.ssh/config already includes config.local."
    elif [ "$DRY_RUN" = true ]; then
        log_info "Would add the Includes to $SSH_CONFIG_FILE"
    elif [ ! -f "$SSH_CONFIG_FILE" ]; then
        log_info "Populating ~/.ssh/config..."
        cat << 'EOF' > "$SSH_CONFIG_FILE"
Include ~/.ssh/config.local
Include ~/.akrista/config/ssh/config
EOF
        chmod 600 "$SSH_CONFIG_FILE"
        log_success "~/.ssh/config configured."
    else
        log_info "Adding missing Includes to ~/.ssh/config..."
        cp -p "$SSH_CONFIG_FILE" "$SSH_CONFIG_FILE.bak-$(date +%Y%m%d%H%M%S)"
        {
            printf 'Include ~/.ssh/config.local\nInclude ~/.akrista/config/ssh/config\n'
            cat "$SSH_CONFIG_FILE"
        } > "$SSH_CONFIG_FILE.tmp" && mv "$SSH_CONFIG_FILE.tmp" "$SSH_CONFIG_FILE"
        chmod 600 "$SSH_CONFIG_FILE"
        log_success "~/.ssh/config now includes config.local."
    fi
fi

echo ""
echo -e "${GREEN}Installation completed.${NC}"
echo "Reload your shell or restart your terminal to apply changes."
echo ""

if ! want shell || [ "$DRY_RUN" = true ]; then
    exit 0
fi

case "$SHELL" in
    *zsh)
        log_success "Default shell is already zsh." ;;
    *)
        if command -v zsh &> /dev/null; then
            log_info "Changing default shell to zsh..."
            if [ "$OS" = "Termux" ]; then
                chsh -s zsh
            else
                if command -v chsh &> /dev/null; then
                    sudo chsh -s "$(command -v zsh)" "$USER"
                else
                    log_warn "chsh command not found. Please change your default shell to zsh manually."
                fi
            fi
            log_info "Switching current session to zsh..."
            exec zsh -l </dev/tty;
        else
            log_warn "zsh is not installed. Cannot change default shell."
        fi
        ;;
esac
exit
'@
# '

# PowerShell installer for Windows

function Write-LogInfo ($message) {
    Write-Host "[INFO] $message" -ForegroundColor Blue
}

function Write-LogSuccess ($message) {
    Write-Host "[SUCCESS] $message" -ForegroundColor Green
}

function Write-LogWarning ($message) {
    Write-Host "[WARNING] $message" -ForegroundColor Yellow
}

function Write-LogError ($message) {
    Write-Host "[ERROR] $message" -ForegroundColor Red
}

Write-LogInfo "Initializing Windows setup..."

$Force = $args -contains "--force" -or $args -contains "-f" -or $args -contains "-Force"

if ($Force) {
    Write-LogInfo "Force flag enabled (reinstalls tools; configs are never overwritten)."
}

$AllowCopy = $args -contains "--allow-copy"
$DryRun = $args -contains "--dry-run" -or $args -contains "-DryRun"

$defaultComponents = 'packages', 'shell', 'guidelines', 'agents', 'skills', 'system', 'firefox'
# ssh-login only exists on Linux; it is accepted here so the same -Only list works on both.
$allComponents = $defaultComponents + 'ssh-login'
$only = $null
for ($i = 0; $i -lt $args.Count; $i++) {
    if ("$($args[$i])" -in '--only', '-Only') {
        if ($i + 1 -ge $args.Count) {
            Write-LogError "-Only needs a list: $($allComponents -join ', ')"
            return
        }
        $only = @($args[$i + 1]) -join ','
    }
}
# Checklist: arrows move, space ticks, Enter applies. Returns the ticked names joined by commas, empty to cancel.
function Select-Components {
    $labels = 'tools, runtimes and fonts', 'shell, git, terminal and editor files',
        'your block in the AI guideline files', 'AI agent settings', 'agent skills', 'SSH client, Docker, containers',
        'Firefox user.js and theme'
    $on = @($true) * $defaultComponents.Count
    $cur = 0
    $drawn = $false
    Write-Host 'What should I apply?  (arrows move, space ticks, a all/none, Enter applies, q quits)'
    while ($true) {
        if ($drawn) { [Console]::SetCursorPosition(0, [Console]::CursorTop - $on.Count) }
        $drawn = $true
        for ($i = 0; $i -lt $on.Count; $i++) {
            Write-Host ('{0} [{1}] {2,-11} {3}' -f $(if ($i -eq $cur) { '>' } else { ' ' }), $(if ($on[$i]) { 'x' } else { ' ' }), $defaultComponents[$i], $labels[$i])
        }
        $key = [Console]::ReadKey($true)
        switch ("$($key.Key)") {
            { $_ -in 'UpArrow', 'K' } { $cur = ($cur + $on.Count - 1) % $on.Count }
            { $_ -in 'DownArrow', 'J' } { $cur = ($cur + 1) % $on.Count }
            'Spacebar' { $on[$cur] = -not $on[$cur] }
            'A' { $all = $on -contains $false; $on = @($all) * $on.Count }
            'Q' { return '' }
            'Enter' { return (@(0..($on.Count - 1) | Where-Object { $on[$_] } | ForEach-Object { $defaultComponents[$_] }) -join ',') }
        }
    }
}

if ($null -eq $only -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
    try {
        $only = Select-Components
        if (-not $only) {
            Write-LogInfo "Nothing selected; nothing was changed."
            return
        }
    } catch {
        Write-Verbose "No interactive prompt available: $_"
    }
}
$components = @("$only" -split '[,\s]+' | Where-Object { $_ })
if (-not $components) { $components = $defaultComponents }
$unknown = @($components | Where-Object { $_ -notin $allComponents })
if ($unknown) {
    Write-LogError "Unknown component '$($unknown -join ', ')'. Valid: $($allComponents -join ', ')"
    return
}
Write-LogInfo "Components: $($components -join ', ')"
if ($DryRun) {
    Write-LogInfo "Dry run: nothing will be written."
}

function Test-SymlinkSupport {
    $probeDir = Join-Path ([IO.Path]::GetTempPath()) ("symlink-probe-" + [guid]::NewGuid().ToString("N"))
    try {
        New-Item -ItemType Directory -Path $probeDir -Force | Out-Null
        $target = Join-Path $probeDir "target.txt"
        Set-Content -LiteralPath $target -Value "probe"
        New-Item -ItemType SymbolicLink -Path (Join-Path $probeDir "link.txt") -Value $target -ErrorAction Stop | Out-Null
        return $true
    } catch {
        return $false
    } finally {
        Remove-Item -LiteralPath $probeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# This installer links your dotfiles to the repository. Without symlink rights it would silently
# copy them and they would drift, so stop before touching anything.
if (-not $DryRun -and -not (Test-SymlinkSupport)) {
    if ($AllowCopy) {
        Write-LogWarning "Symlinks are not available: files will be COPIED instead of linked (--allow-copy)."
    } else {
        Write-LogError "Symlinks cannot be created on this machine."
        Write-LogError "Enable Developer Mode (Settings > System > For developers) or run PowerShell as Administrator, then run this again."
        Write-LogError "To continue anyway and accept copies that will not follow the repository, pass --allow-copy."
        return
    }
}

# Windows symlink helper with Junction/Copy fallback
function Link-File {
    param (
        [string]$SourcePath,
        [string]$TargetPath,
        [string]$Name
    )
    if (Test-Path -LiteralPath $SourcePath) {
        $sourceItem = Get-Item -LiteralPath $SourcePath -Force
        $sourceFull = $sourceItem.FullName.TrimEnd('\')
        $isDir = $sourceItem.PSIsContainer
        $alreadyLinked = $false

        $parentDir = Split-Path -Path $TargetPath -Parent
        if (-not $DryRun -and $parentDir -and -not (Test-Path -LiteralPath $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }

        if (Test-Path -LiteralPath $TargetPath) {
            $item = Get-Item -LiteralPath $TargetPath -Force
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                $targets = @($item.Target) | Where-Object { $_ } | ForEach-Object {
                    try {
                        [System.IO.Path]::GetFullPath($_).TrimEnd('\')
                    } catch {
                        $_.TrimEnd('\')
                    }
                }
                if ($targets -contains $sourceFull -or $item.Target -contains $SourcePath) {
                    Write-LogSuccess "$Name is already linked to the repository version."
                    $alreadyLinked = $true
                }
            }

            if (-not $alreadyLinked -and -not $DryRun) {
                $backupPath = "$TargetPath.bak-$(Get-Date -Format 'yyyyMMddHHmmss')"
                Write-LogInfo "Backing up existing $TargetPath to $backupPath..."
                Move-Item -LiteralPath $TargetPath -Destination $backupPath -Force
            }
        }

        if (-not $alreadyLinked -and $DryRun) {
            Write-LogInfo "Would link $TargetPath -> $sourceFull"
        } elseif (-not $alreadyLinked) {
            Write-LogInfo "Creating symlink for $Name..."
            try {
                New-Item -ItemType SymbolicLink -Path $TargetPath -Value $sourceItem.FullName -ErrorAction Stop | Out-Null
                Write-LogSuccess "Linked $Name"
            } catch {
                if ($isDir) {
                    try {
                        New-Item -ItemType Junction -Path $TargetPath -Value $sourceItem.FullName -ErrorAction Stop | Out-Null
                        Write-LogSuccess "Linked $Name (junction)"
                        return
                    } catch {}
                }
                Write-LogWarning "Failed to create symlink for $Name. Copying instead..."
                Copy-Item -LiteralPath $sourceItem.FullName -Destination $TargetPath -Force -Recurse
            }
        }
    }
}

# Apps such as Claude Code, Zed, OpenCode and agy rewrite their own settings file and replace a symlink with a
# regular file, so these files are never linked: a base file with the shared keys is merged into them.
# A legacy symlink left by an older install is turned into a regular file with the same content.
function Remove-LegacySymlink {
    param (
        [string]$LivePath,
        [string]$Name
    )
    $liveItem = Get-Item -LiteralPath $LivePath -Force -ErrorAction SilentlyContinue
    if ($liveItem -and ($liveItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        if ($DryRun) {
            Write-LogInfo "Would replace the symlink $LivePath with a regular file"
            return
        }
        # A dangling link cannot be read; it is simply dropped and the file is created again.
        $legacyContent = try { [System.IO.File]::ReadAllBytes($LivePath) } catch { $null }
        Remove-Item -LiteralPath $LivePath -Force
        if ($null -ne $legacyContent) {
            Write-LogInfo "Replacing legacy symlink for $Name with a regular file (the app rewrites it)..."
            [System.IO.File]::WriteAllBytes($LivePath, $legacyContent)
        }
    }
}

# Reads a JSON or JSONC object; throws when the file cannot be understood.
function Read-Jsonc {
    param ([string]$Path)
    $string = '"(?:\\.|[^"\\])*"'
    $text = [System.IO.File]::ReadAllText($Path)
    $text = [regex]::Replace($text, "($string)|//[^\n]*|/\*[\s\S]*?\*/", '$1')
    $text = [regex]::Replace($text, "($string)|,(?=\s*[}\]])", '$1')
    if (-not $text.TrimStart().StartsWith('{')) { throw 'not a JSON object' }
    $options = @{}
    # Newer PowerShell turns date-like strings into dates, which would rewrite them.
    if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) { $options.DateKind = 'String' }
    $text | ConvertFrom-Json @options
}

# Enforces the shared keys of a tracked base file onto an app-owned JSON file. Only keys present in the base are
# touched (objects merge recursively, lists gain the missing entries, otherwise base wins); everything else
# (env, secrets, per-device plugins) is kept. The file is rewritten, after a timestamped backup, only when
# something actually changes. Comments in a JSONC file survive only in that backup.
function Merge-JsonInto {
    param ($Live, $Base)
    $changed = $false
    foreach ($property in $Base.PSObject.Properties) {
        $current = $Live.PSObject.Properties[$property.Name]
        if (-not $current) {
            $Live | Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value
            $changed = $true
        } elseif ($property.Value -is [System.Management.Automation.PSCustomObject] -and $current.Value -is [System.Management.Automation.PSCustomObject]) {
            if (Merge-JsonInto -Live $current.Value -Base $property.Value) { $changed = $true }
        } elseif ($property.Value -is [array] -and $current.Value -is [array]) {
            $present = @($current.Value | ForEach-Object { ConvertTo-Json $_ -Depth 100 -Compress })
            $missing = @($property.Value | Where-Object { $present -cnotcontains (ConvertTo-Json $_ -Depth 100 -Compress) })
            if ($missing.Count) {
                $current.Value = @($current.Value) + $missing
                $changed = $true
            }
        } elseif ((ConvertTo-Json $current.Value -Depth 100 -Compress) -cne (ConvertTo-Json $property.Value -Depth 100 -Compress)) {
            $current.Value = $property.Value
            $changed = $true
        }
    }
    return $changed
}

function Merge-AppConfigBase {
    param (
        [string]$BasePath,
        [string]$LivePath,
        [string]$Name
    )
    Remove-LegacySymlink -LivePath $LivePath -Name $Name
    if (-not (Test-Path -LiteralPath $LivePath)) {
        if ($DryRun) {
            Write-LogInfo "Would create $LivePath"
        } else {
            Write-LogInfo "Creating $Name..."
            New-Item -ItemType Directory -Path (Split-Path -Path $LivePath -Parent) -Force | Out-Null
            Copy-Item -LiteralPath $BasePath -Destination $LivePath
        }
        return
    }
    try {
        $live = Read-Jsonc -Path $LivePath
        $base = Read-Jsonc -Path $BasePath
    } catch {
        Write-LogWarning "$Name could not be parsed; left untouched."
        return
    }
    if (-not (Merge-JsonInto -Live $live -Base $base)) {
        Write-LogSuccess "$Name already matches the shared settings."
    } elseif ($DryRun) {
        Write-LogInfo "Would update $LivePath"
    } else {
        $backup = "$LivePath.bak-$(Get-Date -Format 'yyyyMMddHHmmss')"
        Copy-Item -LiteralPath $LivePath -Destination $backup
        [System.IO.File]::WriteAllText($LivePath, ($live | ConvertTo-Json -Depth 100), (New-Object System.Text.UTF8Encoding($false)))
        Write-LogInfo "Applied shared settings to $Name (backup: $backup)"
    }
}

# Follows a chain of links and returns the final path, whether or not it exists.
function Resolve-LinkPath {
    param ([string]$Path)
    for ($hop = 0; $hop -lt 10; $hop++) {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
        if (-not $item -or -not ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { break }
        $next = @($item.Target)[0]
        if (-not $next) { break }
        if (-not [System.IO.Path]::IsPathRooted($next)) { $next = Join-Path (Split-Path -Path $Path -Parent) $next }
        $Path = [System.IO.Path]::GetFullPath($next)
    }
    return $Path
}

# Keeps the shared guidelines in a marked block of a real file; everything outside the markers is preserved.
# A symlink is replaced by a real file first, so nothing is ever written through it.
function Sync-Guidelines {
    param (
        [string]$SourcePath,
        [string]$TargetPath,
        [string]$Name
    )
    $parentDir = Split-Path -Path $TargetPath -Parent
    $repoDir = [System.IO.Path]::GetFullPath((Join-Path $HOME ".akrista"))
    if (((Resolve-LinkPath $parentDir) + '\').StartsWith($repoDir + '\', [StringComparison]::OrdinalIgnoreCase)) {
        Write-LogWarning "$Name lives inside the repository; skipped."
        return
    }

    $item = Get-Item -LiteralPath $TargetPath -Force -ErrorAction SilentlyContinue
    if ($item -and $item.PSIsContainer) {
        Write-LogWarning "$Name is a directory; skipped."
        return
    }
    $isLink = [bool]($item -and ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint))

    $source = [System.IO.File]::ReadAllText($SourcePath).Replace("`r", '').TrimEnd()
    $original = ''
    # A link to the repository file holds nothing of its own, and neither does a plain copy of it.
    if ($item -and -not ($isLink -and (Resolve-LinkPath $TargetPath) -eq (Resolve-LinkPath $SourcePath))) {
        $original = try { [System.IO.File]::ReadAllText($TargetPath) } catch {
            if (-not $isLink) { Write-LogWarning "$Name cannot be read; left untouched."; return }
            ''
        }
    }
    $content = $original
    if ($content.Replace("`r", '').TrimEnd() -ceq $source) { $content = '' }

    $newline = if ($content.Contains("`r`n")) { "`r`n" } else { "`n" }
    $block = '<!-- akrista:start -->', $source.Replace("`n", $newline), '<!-- akrista:end -->' -join $newline
    $starts = [regex]::Matches($content, '(?m)^<!-- akrista:start -->(?=\r?$)')
    $ends = [regex]::Matches($content, '(?m)^<!-- akrista:end -->(?=\r?$)')

    if ($starts.Count -eq 0 -and $ends.Count -eq 0) {
        $head = $content.TrimEnd("`r", "`n")
        $updated = if ($head) { $head + $newline + $newline + $block + $newline } else { $block + $newline }
    } elseif ($starts.Count -eq 1 -and $ends.Count -eq 1 -and $starts[0].Index -lt $ends[0].Index) {
        $updated = $content.Substring(0, $starts[0].Index) + $block + $content.Substring($ends[0].Index + $ends[0].Length)
    } else {
        Write-LogWarning "$Name has unbalanced akrista markers; left untouched."
        return
    }

    if ($item -and -not $isLink -and $updated -ceq $original) {
        Write-LogSuccess "$Name guidelines are up to date."
    } elseif ($DryRun) {
        Write-LogInfo "Would update the guidelines block in $TargetPath"
    } else {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        if ($isLink) {
            Remove-Item -LiteralPath $TargetPath -Force
        } elseif ($item) {
            Copy-Item -LiteralPath $TargetPath -Destination "$TargetPath.bak-$(Get-Date -Format 'yyyyMMddHHmmss')"
        }
        [System.IO.File]::WriteAllText($TargetPath, $updated, (New-Object System.Text.UTF8Encoding($false)))
        Write-LogSuccess "Updated the guidelines block in $Name."
    }
}

# Drops a link left by an older install whose source no longer exists in the repository.
function Remove-RetiredLink {
    param ([string]$TargetPath, [string]$OldSource)
    $item = Get-Item -LiteralPath $TargetPath -Force -ErrorAction SilentlyContinue
    if (-not $item -or -not ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return }
    if ([System.IO.Path]::GetFullPath("$(@($item.Target)[0])") -ne [System.IO.Path]::GetFullPath($OldSource)) { return }
    if ($DryRun) {
        Write-LogInfo "Would remove the retired link $TargetPath"
    } else {
        Remove-Item -LiteralPath $TargetPath -Force
        Write-LogInfo "Removed the retired link $TargetPath"
    }
}

function Initialize-RepoConfig {
    param (
        [string]$RepoLocalPath,
        [string]$ExamplePath,
        [string]$LiveTargetPath,
        [string]$Label,
        [switch]$AllowEmptyFallback
    )
    if (Test-Path -LiteralPath $RepoLocalPath) {
        return
    }
    if ($DryRun) {
        Write-LogInfo "Would create $RepoLocalPath and link $LiveTargetPath to it"
        return
    }
    $repoParent = Split-Path -Path $RepoLocalPath -Parent
    if ($repoParent -and -not (Test-Path -LiteralPath $repoParent)) {
        New-Item -ItemType Directory -Path $repoParent -Force | Out-Null
    }
    if ($LiveTargetPath -and (Test-Path -LiteralPath $LiveTargetPath)) {
        $liveItem = Get-Item -LiteralPath $LiveTargetPath -Force
        if (-not ($liveItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            Write-LogInfo "Seeding $Label from existing $LiveTargetPath..."
            Copy-Item -LiteralPath $LiveTargetPath -Destination $RepoLocalPath -Force
            return
        }
    }
    if ($ExamplePath -and (Test-Path -LiteralPath $ExamplePath)) {
        Write-LogInfo "Initializing $Label from template..."
        Copy-Item -LiteralPath $ExamplePath -Destination $RepoLocalPath -Force
    } elseif ($AllowEmptyFallback) {
        Write-LogInfo "Initializing empty $Label..."
        New-Item -ItemType File -Path $RepoLocalPath -Force | Out-Null
    }
}

# Git is needed by every clone below and is not part of Windows.
if (-not $DryRun -and -not (Get-Command git -ErrorAction SilentlyContinue)) {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-LogInfo "Installing Git..."
        winget install --id Git.Git --exact --source winget --accept-source-agreements --accept-package-agreements --silent
        $env:PATH = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + $env:PATH
    }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-LogError "Git is required. Install it from https://git-scm.com/download/win and run this again."
        return
    }
}

# Repositories
function Sync-Repository {
    param ([string]$Url, [string]$Path, [string]$Branch)
    if ($DryRun) {
        Write-LogInfo "Would clone or pull $Path"
    } elseif (-not (Test-Path $Path)) {
        Write-LogInfo "Cloning $Url..."
        New-Item -ItemType Directory -Path (Split-Path $Path -Parent) -Force | Out-Null
        if ($Branch) { git clone -b $Branch $Url $Path } else { git clone $Url $Path }
    } else {
        Write-LogInfo "Repository exists at $Path. Pulling updates..."
        git -C $Path pull
    }
}

$dotfilesPath = Join-Path $HOME ".akrista"
if ($DryRun -and -not (Test-Path $dotfilesPath)) {
    Write-LogError "Dry run needs an existing checkout at $dotfilesPath."
    return
}
if (-not $DryRun) {
    Sync-Repository -Url "https://github.com/akrista/.akrista" -Path $dotfilesPath
    if (Test-Path $dotfilesPath) {
        New-Item -ItemType File -Path (Join-Path $dotfilesPath ".last_update_check") -Force | Out-Null
    }
}

$firefoxDir = Join-Path $HOME ".local\share\firefox-mod"
if ($components -contains 'shell') {
    Sync-Repository -Url "https://github.com/akrista/nvim" -Path (Join-Path $env:LOCALAPPDATA "nvim") -Branch akrista
}
if ($components -contains 'firefox') {
    Sync-Repository -Url "https://github.com/akrista/.firefox" -Path $firefoxDir -Branch akrista
}

# Deploy the Firefox Mod Blur customization into whichever profile Firefox
# actually launches into (the profiles.ini [Install...] Default= entry),
# not a hardcoded profile hash.
$ffProfilesIni = Join-Path $env:APPDATA "Mozilla\Firefox\profiles.ini"
if ($components -notcontains 'firefox') {
    Write-Verbose "Firefox component not selected; Firefox customization skipped."
} elseif ((Test-Path $firefoxDir) -and (Test-Path $ffProfilesIni)) {
    $ffInstallRel = $null
    $inInstallSection = $false
    foreach ($line in Get-Content $ffProfilesIni) {
        if ($line -match '^\[Install') { $inInstallSection = $true; continue }
        if ($line -match '^\[') { $inInstallSection = $false; continue }
        if ($inInstallSection -and $line -match '^Default=(.*)$') {
            $ffInstallRel = $Matches[1]
            break
        }
    }
    if ($ffInstallRel) {
        $ffProfileDir = Join-Path (Split-Path $ffProfilesIni -Parent) $ffInstallRel
        $ffChromeDir = Join-Path $ffProfileDir "chrome"
        Link-File -SourcePath (Join-Path $firefoxDir "user.js") -TargetPath (Join-Path $ffProfileDir "user.js") -Name "Firefox user.js"
        Get-ChildItem -Path $firefoxDir | Where-Object {
            $_.Name -notin @("EXTRA MODS", "README.md", "user.js", ".git")
        } | ForEach-Object {
            Link-File -SourcePath $_.FullName -TargetPath (Join-Path $ffChromeDir $_.Name) -Name "Firefox chrome/$($_.Name)"
        }
    } else {
        Write-LogWarning "Could not determine the active Firefox profile from $ffProfilesIni. Skipping Firefox customization."
    }
} else {
    Write-LogWarning "No Firefox profile found. Skipping Firefox customization."
}

# PowerShell tools; setup.ps1 also links $PROFILE to this checkout unless the shell component is left out.
if ($components -contains 'packages' -and $DryRun) {
    Write-LogInfo "Would install or update tools and fonts through config/pwsh/setup.ps1 (not previewed)."
} elseif ($components -contains 'packages') {
    Write-LogInfo "Running PowerShell setup..."
    # The default policy blocks script files, even when this installer arrived through `irm | iex`.
    if ((Get-ExecutionPolicy) -in 'Restricted', 'AllSigned') {
        Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process -Force
    }
    $setupArgs = @($args)
    if ($components -notcontains 'shell') { $setupArgs += '--skip-profile' }
    & (Join-Path $dotfilesPath "config/pwsh/setup.ps1") @setupArgs
}

# Configuration dotfiles
Write-LogInfo "Applying configuration files..."

if ($components -contains 'shell') {
    Link-File -SourcePath (Join-Path $dotfilesPath "config/pwsh/Microsoft.PowerShell_profile.ps1") -TargetPath $PROFILE.CurrentUserCurrentHost -Name "PowerShell profile"
    Link-File -SourcePath (Join-Path $dotfilesPath "config/git/.gitconfig") -TargetPath (Join-Path $HOME ".gitconfig") -Name ".gitconfig"
    Link-File -SourcePath (Join-Path $dotfilesPath "config/sqlite/.sqliterc") -TargetPath (Join-Path $HOME ".sqliterc") -Name ".sqliterc"
    Link-File -SourcePath (Join-Path $dotfilesPath "config/alacritty/alacritty.windows.toml") -TargetPath (Join-Path $env:APPDATA "alacritty\alacritty.toml") -Name "alacritty.toml"
    Link-File -SourcePath (Join-Path $dotfilesPath "config/zellij/config.kdl") -TargetPath (Join-Path $HOME ".config\zellij\config.kdl") -Name "zellij config.kdl"

    $zedDir = Join-Path $env:APPDATA "Zed"
    Merge-AppConfigBase -BasePath (Join-Path $dotfilesPath "config/zed/settings.base.json") -LivePath (Join-Path $zedDir "settings.json") -Name "zed settings.json"
    Link-File -SourcePath (Join-Path $dotfilesPath "config/zed/keymap.json") -TargetPath (Join-Path $zedDir "keymap.json") -Name "zed keymap.json"

    $gitRepoLocal = Join-Path $dotfilesPath "config/git/.gitconfig.local"
    $gitTarget = Join-Path $HOME ".gitconfig.local"
    Initialize-RepoConfig `
        -RepoLocalPath $gitRepoLocal `
        -ExamplePath (Join-Path $dotfilesPath "config/git/.gitconfig.local.example") `
        -LiveTargetPath $gitTarget `
        -Label "config/git/.gitconfig.local" `
        -AllowEmptyFallback
    Link-File -SourcePath $gitRepoLocal -TargetPath $gitTarget -Name ".gitconfig.local"

    $envRepoLocal = Join-Path $dotfilesPath "config/env/.env.local"
    $envTarget = Join-Path $HOME ".env.local"
    Initialize-RepoConfig `
        -RepoLocalPath $envRepoLocal `
        -ExamplePath (Join-Path $dotfilesPath "config/env/.env.local.example") `
        -LiveTargetPath $envTarget `
        -Label "config/env/.env.local" `
        -AllowEmptyFallback
    Link-File -SourcePath $envRepoLocal -TargetPath $envTarget -Name ".env.local"
}

if ($components -contains 'agents') {
    Merge-AppConfigBase -BasePath (Join-Path $dotfilesPath "slop/claude/settings.base.json") -LivePath (Join-Path $HOME ".claude\settings.json") -Name "claude settings.json"

    # maga itself is installed by config/pwsh/setup.ps1 on Windows; only its settings are linked here.
    $magaDir = Join-Path $HOME ".config\maga"
    Link-File -SourcePath (Join-Path $dotfilesPath "slop/maga/settings.toml") -TargetPath (Join-Path $magaDir "settings.toml") -Name "maga settings.toml"
    Link-File -SourcePath (Join-Path $dotfilesPath "slop/maga/skills.toml") -TargetPath (Join-Path $magaDir "skills.toml") -Name "maga skills.toml"

    $opencodeDir = Join-Path $HOME ".config\opencode"
    $opencodeConfig = Join-Path $opencodeDir "opencode.json"
    if (-not (Test-Path -LiteralPath $opencodeConfig) -and (Test-Path -LiteralPath "${opencodeConfig}c")) { $opencodeConfig = "${opencodeConfig}c" }
    Merge-AppConfigBase -BasePath (Join-Path $dotfilesPath "slop/opencode/opencode.base.json") -LivePath $opencodeConfig -Name "opencode.json"
    Merge-AppConfigBase -BasePath (Join-Path $dotfilesPath "slop/opencode/cli.base.json") -LivePath (Join-Path $opencodeDir "cli.json") -Name "opencode cli.json"
    Remove-RetiredLink -TargetPath (Join-Path $opencodeDir "tui.json") -OldSource (Join-Path $dotfilesPath "slop/opencode/tui.json")
    Link-File -SourcePath (Join-Path $dotfilesPath "slop/opencode/themes") -TargetPath (Join-Path $opencodeDir "themes") -Name "opencode themes"

    $agyConfigBase = Join-Path $dotfilesPath "slop/agy/config.base.json"
    Merge-AppConfigBase -BasePath $agyConfigBase -LivePath (Join-Path $HOME ".gemini\config\config.json") -Name "antigravity config.json"
    Merge-AppConfigBase -BasePath $agyConfigBase -LivePath (Join-Path $HOME ".gemini\antigravity-cli\config.json") -Name "antigravity-cli config.json"
}

if ($components -contains 'skills') {
    $skillsLockLocal = Join-Path $dotfilesPath "slop/skills-lock.json"
    Link-File -SourcePath $skillsLockLocal -TargetPath (Join-Path $HOME "skills-lock.json") -Name "skills-lock.json"

    if ($DryRun) {
        Write-LogInfo "Would restore agent skills with 'bunx skills experimental_install' (not previewed)."
    } elseif ((Test-Path $skillsLockLocal) -and (Get-Command bunx -ErrorAction SilentlyContinue)) {
        Write-LogInfo "Synchronizing Agent Skills via bunx skills..."
        try {
            Push-Location $HOME
            bunx -y skills experimental_install 2>$null
        } catch {
            Write-LogWarning "Could not run skills automatically."
        } finally {
            Pop-Location
        }
    }

    # Expose shared ~/.agents/skills copies to Antigravity and Gemini CLI.
    $geminiSkillsDir = Join-Path $HOME ".gemini\config\skills"
    if (-not $DryRun) { New-Item -ItemType Directory -Path $geminiSkillsDir -Force | Out-Null }
    $agentsSkillsDir = Join-Path $HOME ".agents\skills"
    if (Test-Path $agentsSkillsDir) {
        Get-ChildItem -Path $agentsSkillsDir -Directory | ForEach-Object {
            $skillName = $_.Name
            Link-File -SourcePath $_.FullName `
                -TargetPath (Join-Path $geminiSkillsDir $skillName) `
                -Name "Antigravity $skillName skill"
        }
    }
    Link-File -SourcePath $geminiSkillsDir `
        -TargetPath (Join-Path $HOME ".gemini\skills") `
        -Name "Gemini CLI skills directory"
}

$guidelinesFile = Join-Path $dotfilesPath "slop/guidelines/AGENTS.md"
if ($components -contains 'guidelines' -and (Test-Path $guidelinesFile)) {
    $guidelineTargets = [ordered]@{
        ".claude\CLAUDE.md"               = "Claude Code global CLAUDE.md"
        ".copilot\copilot-instructions.md" = "GitHub Copilot global instructions"
        ".copilot\AGENTS.md"              = "GitHub Copilot CLI global AGENTS.md"
        ".config\opencode\AGENTS.md"      = "OpenCode global AGENTS.md"
        ".gemini\GEMINI.md"               = "Antigravity (agy) global GEMINI.md"
        ".gemini\AGENTS.md"               = "Antigravity (agy) global AGENTS.md (cross-tool)"
        ".pi\agent\AGENTS.md"             = "Pi global AGENTS.md"
        ".grok\AGENTS.md"                 = "Grok CLI global AGENTS.md"
        # maga's canonical guidelines file; it compares every harness file against it.
        ".agents\AGENTS.md"               = "maga canonical AGENTS.md"
    }
    foreach ($target in $guidelineTargets.GetEnumerator()) {
        Sync-Guidelines -SourcePath $guidelinesFile -TargetPath (Join-Path $HOME $target.Key) -Name $target.Value
    }
}

if ($components -contains 'system') {
    $sshDir = Join-Path $HOME ".ssh"
    if (-not $DryRun -and -not (Test-Path $sshDir)) {
        New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
    }

    $sshRepoLocal = Join-Path $dotfilesPath "config/ssh/config.local"
    $sshLocalTarget = Join-Path $sshDir "config.local"
    Initialize-RepoConfig `
        -RepoLocalPath $sshRepoLocal `
        -ExamplePath (Join-Path $dotfilesPath "config/ssh/config.local.example") `
        -LiveTargetPath $sshLocalTarget `
        -Label "config/ssh/config.local" `
        -AllowEmptyFallback
    Link-File -SourcePath $sshRepoLocal -TargetPath $sshLocalTarget -Name ".ssh/config.local"

    $sshConfigFile = Join-Path $sshDir "config"
    # OpenSSH rejects a byte order mark, which Windows PowerShell adds with -Encoding utf8.
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $sshIncludes = "Include ~/.ssh/config.local`nInclude ~/.akrista/config/ssh/config`n"
    $sshUpdated = $null
    if (-not (Test-Path $sshConfigFile)) {
        $sshUpdated = $sshIncludes
    } else {
        $sshExisting = [System.IO.File]::ReadAllText($sshConfigFile)
        if ($sshExisting -notmatch '(?m)^Include ~/\.ssh/config\.local\r?$') {
            $sshUpdated = $sshIncludes + $sshExisting
        } elseif ([System.IO.File]::ReadAllBytes($sshConfigFile)[0] -eq 0xEF) {
            $sshUpdated = $sshExisting
        }
    }
    if ($null -eq $sshUpdated) {
        Write-LogSuccess "~/.ssh/config already includes config.local."
    } elseif ($DryRun) {
        Write-LogInfo "Would update $sshConfigFile"
    } else {
        if (Test-Path $sshConfigFile) {
            Copy-Item -LiteralPath $sshConfigFile -Destination "$sshConfigFile.bak-$(Get-Date -Format 'yyyyMMddHHmmss')"
        }
        Write-LogInfo "Updating ~/.ssh/config..."
        [System.IO.File]::WriteAllText($sshConfigFile, $sshUpdated, $utf8NoBom)
    }
}

Write-Host ""
Write-Host "Installation completed." -ForegroundColor Green
Write-Host "Reload your shell or restart your terminal to apply changes." -ForegroundColor Yellow
Write-Host ""
