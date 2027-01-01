#!/usr/bin/env bash
# install.sh — Arch Linux dotfiles installer
#
# Restores ~/.config into a bare ~/.dotfiles repository (sparse checkout),
# installs packages, applies system configuration and generates the initial
# matugen palette.

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOT_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
BACKUP_ROOT="${DOTFILES_BACKUP_DIR:-$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)}"
SPARSE_PATTERN="/.config/"
THEME_CONFIG="$HOME/.config/quickshell/matugen/config.toml"
THEME_COLORS="$HOME/.config/quickshell/theme/colors.json"

DRY_RUN=0
ASSUME_YES=0
FORCE_THEME=0
DO_PACKAGES=1
DO_DOTFILES=1
DO_SYSTEM=1
DO_THEME=1
REMOTE_OVERRIDE=""
STEP_NO=0
TOTAL_STEPS=0
SUDO_KEEPALIVE_PID=""
BACKUP_CREATED=0

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\e[0m'
  C_BOLD=$'\e[1m'
  C_DIM=$'\e[2m'
  C_RED=$'\e[31m'
  C_GREEN=$'\e[32m'
  C_YELLOW=$'\e[33m'
  C_MAGENTA=$'\e[35m'
  C_CYAN=$'\e[36m'
else
  C_RESET="" C_BOLD="" C_DIM="" C_RED="" C_GREEN="" C_YELLOW="" C_MAGENTA="" C_CYAN=""
fi

cleanup() {
  local rc=$?
  if [[ -n "$SUDO_KEEPALIVE_PID" ]]; then
    kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
  fi
  if (( rc != 0 )); then
    printf '\n%s✗ Installation failed.%s\n' "$C_RED" "$C_RESET" >&2
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'printf "%s!%s Error at line %s: %s\n" "$C_YELLOW" "$C_RESET" "$LINENO" "$BASH_COMMAND" >&2' ERR

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  -y, --yes             Non-interactive; accept the default answer for prompts
  -n, --dry-run         Show what would be done without making changes
      --no-packages     Skip package installation
      --no-dotfiles     Skip restoring ~/.config from the repository
      --no-system       Skip system configs, services and firewall rules
      --no-theme        Skip initial matugen theme generation
      --force-theme     Regenerate the theme even if files already exist
      --remote URL      Override the dotfiles Git remote (URL or local path)
      --save-packages   Export installed packages to packages/*.txt and exit
  -h, --help            Show this help

Environment:
  DOTFILES_DIR          Bare git directory (default: ~/.dotfiles)
  DOTFILES_BACKUP_DIR   Backup directory (default: ~/.dotfiles-backup-<time>)
  NO_COLOR              Disable colored output

Examples:
  ./install.sh                    Interactive full install
  ./install.sh --dry-run          Preview every action
  ./install.sh --yes              Unattended full install
  ./install.sh --no-packages      Restore dotfiles/system config only
EOF
}

info() { printf '%s▸%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }
ok() { printf '%s✓%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die() {
  printf '%s✗%s %s\n' "$C_RED" "$C_RESET" "$*" >&2
  exit 1
}

section() {
  STEP_NO=$((STEP_NO + 1))
  printf '\n%s%s %s/%s · %s%s\n' "$C_BOLD" "$C_MAGENTA" "$STEP_NO" "$TOTAL_STEPS" "$1" "$C_RESET"
  printf '%s────────────────────────────────────────────────────────────%s\n' "$C_DIM" "$C_RESET"
}

run() {
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s %s\n' "$C_DIM" "$C_RESET" "$(printf '%q ' "$@")"
  else
    "$@"
  fi
}

run_soft() {
  if (( DRY_RUN )); then
    run "$@"
  else
    "$@" || warn "Command failed (continuing): $*"
  fi
}

confirm() {
  local question="$1" default="${2:-y}" reply suffix
  if (( ASSUME_YES )); then
    [[ "$default" == y ]]
    return
  fi
  if [[ ! -t 0 ]]; then
    [[ "$default" == y ]]
    return
  fi
  suffix="[Y/n]"
  [[ "$default" == n ]] && suffix="[y/N]"
  while true; do
    read -r -p "$(printf '%s?%s %s %s ' "$C_CYAN" "$C_RESET" "$question" "$suffix")" reply || reply=""
    reply="${reply:-$default}"
    case "$reply" in
      y | Y | yes | YES) return 0 ;;
      n | N | no | NO) return 1 ;;
    esac
  done
}

ensure_sudo() {
  if (( DRY_RUN )); then return 0; fi
  if ! command -v sudo >/dev/null 2>&1; then
    die "sudo is required. As root run: pacman -S sudo && usermod -aG wheel \"$USER\""
  fi
  info "Requesting sudo privileges..."
  sudo -v || die "sudo authentication failed."
  if [[ -z "$SUDO_KEEPALIVE_PID" ]]; then
    (while sleep 50; do sudo -n true 2>/dev/null || exit; done) &
    SUDO_KEEPALIVE_PID=$!
  fi
}

ensure_backup_root() {
  if (( ! BACKUP_CREATED )); then
    mkdir -p "$BACKUP_ROOT"
    BACKUP_CREATED=1
  fi
}

load_packages() {
  local file="$1" line
  PACKAGES=()
  [[ -f "$file" ]] || die "Package list not found: $file"
  while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    PACKAGES+=("$line")
  done <"$file"
}

is_enabled() {
  systemctl is-enabled --quiet "$1" 2>/dev/null
}

step_packages() {
  section "Packages"
  local -a official_pkgs=() aur_pkgs=() hw_pkgs=()

  load_packages "$SCRIPT_DIR/packages/pacman.txt"
  official_pkgs=("${PACKAGES[@]}")
  load_packages "$SCRIPT_DIR/packages/aur.txt"
  aur_pkgs=("${PACKAGES[@]}")
  load_packages "$SCRIPT_DIR/packages/hardware-intel.txt"
  hw_pkgs=("${PACKAGES[@]}")

  if (( ${#aur_pkgs[@]} > 0 )) && ! command -v paru >/dev/null 2>&1; then
    info "Installing bootstrap tools (git, base-devel)..."
    run sudo pacman -S --needed --noconfirm git base-devel
  fi

  if (( ${#official_pkgs[@]} > 0 )); then
    info "Installing ${#official_pkgs[@]} official packages..."
    run sudo pacman -S --needed --noconfirm "${official_pkgs[@]}"
  fi

  if (( ${#hw_pkgs[@]} > 0 )); then
    local hw_default=n
    if grep -qiE 'vendor_id[[:space:]]*:[[:space:]]*GenuineIntel' /proc/cpuinfo 2>/dev/null; then
      hw_default=y
    fi
    if confirm "Install optional Intel platform packages (${#hw_pkgs[@]})?" "$hw_default"; then
      info "Installing optional hardware packages..."
      run sudo pacman -S --needed --noconfirm "${hw_pkgs[@]}"
    fi
  fi

  if (( ${#aur_pkgs[@]} > 0 )); then
    if ! command -v paru >/dev/null 2>&1; then
      info "Bootstrapping paru from AUR (paru-bin)..."
      if (( DRY_RUN )); then
        run git clone --depth=1 https://aur.archlinux.org/paru-bin.git /tmp/paru-bin
        printf '%s[dry-run]%s (cd /tmp/paru-bin && makepkg -si --needed --noconfirm)\n' "$C_DIM" "$C_RESET"
      else
        local tmp
        tmp="$(mktemp -d)"
        git clone --depth=1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
        (cd "$tmp/paru-bin" && makepkg -si --needed --noconfirm)
        rm -rf "$tmp"
      fi
    fi
    info "Installing ${#aur_pkgs[@]} AUR packages..."
    local -a paru_args=(-S --needed --noconfirm)
    if (( ! DRY_RUN )) && paru --help 2>/dev/null | grep -q -- '--skipreview'; then
      paru_args+=(--skipreview)
    fi
    run paru "${paru_args[@]}" "${aur_pkgs[@]}"
  fi

  if command -v fc-cache >/dev/null 2>&1 || (( DRY_RUN )); then
    run_soft fc-cache -f
  fi
  if command -v bat >/dev/null 2>&1 || (( DRY_RUN )); then
    run_soft bat cache --build
  fi
  ok "Packages installed"
}

backup_home_conflicts() {
  local -a ref_git
  local ref conflicts=0 entry meta mode path target link same backup

  if (( DRY_RUN )); then
    ref_git=(git -C "$SCRIPT_DIR")
    if git -C "$SCRIPT_DIR" rev-parse --verify --quiet refs/remotes/origin/main >/dev/null 2>&1; then
      ref="origin/main"
    else
      ref="HEAD"
    fi
  else
    if ! git --git-dir="$DOT_DIR" rev-parse --verify --quiet refs/remotes/origin/main >/dev/null 2>&1; then
      die "Remote branch 'main' not found in $DOT_DIR (origin)"
    fi
    ref_git=(git --git-dir="$DOT_DIR")
    ref="origin/main"
  fi

  while IFS= read -r -d '' entry; do
    meta="${entry%%$'\t'*}"
    path="${entry#*$'\t'}"
    mode="${meta%% *}"
    [[ -n "$path" ]] || continue
    target="$HOME/$path"
    [[ -e "$target" || -L "$target" ]] || continue

    same=0
    if [[ "$mode" == "120000" ]]; then
      if [[ -L "$target" ]]; then
        link="$("${ref_git[@]}" cat-file blob "$ref:$path" 2>/dev/null || true)"
        [[ "$(readlink "$target")" == "$link" ]] && same=1
      fi
    elif [[ -f "$target" && ! -L "$target" ]]; then
      if "${ref_git[@]}" cat-file blob "$ref:$path" 2>/dev/null | cmp -s - "$target"; then
        same=1
      fi
    fi
    if (( same )); then continue; fi

    conflicts=$((conflicts + 1))
    backup="$BACKUP_ROOT/home/$path"
    if (( DRY_RUN )); then
      info "[dry-run] would back up $target -> $backup and replace it"
    else
      ensure_backup_root
      mkdir -p "$(dirname "$backup")"
      cp -a "$target" "$backup"
      rm -rf -- "$target"
      info "Backed up $path"
    fi
  done < <("${ref_git[@]}" ls-tree -r -z "$ref" -- .config)

  if (( conflicts == 0 )); then
    ok "No conflicting files in ~/.config"
  elif (( DRY_RUN )); then
    ok "$conflicts conflicting file(s) would be backed up to $BACKUP_ROOT/home"
  else
    ok "$conflicts conflicting file(s) backed up to $BACKUP_ROOT/home"
  fi
}

step_dotfiles() {
  section "Dotfiles"
  local remote="$REMOTE_OVERRIDE" fresh=0
  if [[ -z "$remote" ]] && git -C "$SCRIPT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    remote="$(git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || true)"
  fi

  if [[ -e "$DOT_DIR" ]]; then
    if ! git --git-dir="$DOT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
      die "$DOT_DIR exists but is not a Git directory. Move it away and re-run."
    fi
    info "Using existing dotfiles repository at $DOT_DIR"
  else
    fresh=1
    [[ -n "$remote" ]] || die "Cannot determine repository URL. Re-run with --remote <url>."
    info "Creating bare repository at $DOT_DIR"
    run git -c init.defaultBranch=main init --bare "$DOT_DIR"
    run git --git-dir="$DOT_DIR" config core.bare true
    run git --git-dir="$DOT_DIR" config status.showUntrackedFiles no
    run git --git-dir="$DOT_DIR" remote add origin "$remote"
  fi

  if (( ! fresh )); then
    if [[ -n "$REMOTE_OVERRIDE" ]]; then
      run git --git-dir="$DOT_DIR" remote set-url origin "$REMOTE_OVERRIDE"
    elif ! git --git-dir="$DOT_DIR" remote get-url origin >/dev/null 2>&1; then
      [[ -n "$remote" ]] || die "Cannot determine repository URL. Re-run with --remote <url>."
      run git --git-dir="$DOT_DIR" remote add origin "$remote"
    fi
  fi

  run git --git-dir="$DOT_DIR" config core.bare true
  run git --git-dir="$DOT_DIR" config status.showUntrackedFiles no
  run git --git-dir="$DOT_DIR" config core.sparseCheckout true
  run git --git-dir="$DOT_DIR" config core.sparseCheckoutCone false
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s write %s/info/sparse-checkout: %s\n' "$C_DIM" "$C_RESET" "$DOT_DIR" "$SPARSE_PATTERN"
  else
    mkdir -p "$DOT_DIR/info"
    printf '%s\n' "$SPARSE_PATTERN" >"$DOT_DIR/info/sparse-checkout"
  fi
  run git --git-dir="$DOT_DIR" fetch --prune origin

  backup_home_conflicts

  if (( DRY_RUN )); then
    printf '%s[dry-run]%s git --git-dir=%q --work-tree=%q checkout -f -B main origin/main\n' \
      "$C_DIM" "$C_RESET" "$DOT_DIR" "$HOME"
  else
    git --git-dir="$DOT_DIR" --work-tree="$HOME" checkout -f -B main origin/main
    git --git-dir="$DOT_DIR" config branch.main.remote origin
    git --git-dir="$DOT_DIR" config branch.main.merge refs/heads/main
    ok "Dotfiles restored to $HOME/.config"
  fi

  local -a dirs=(
    "$HOME/.config/mpd/playlists"
    "$HOME/.config/quickshell/state"
    "$HOME/.config/quickshell/theme"
    "$HOME/.config/zsh/plugins"
    "$HOME/.config/bat/themes"
    "$HOME/.config/btop/themes"
    "$HOME/.config/fzf/themes"
    "$HOME/.config/kitty/themes"
    "$HOME/.config/lazygit/themes"
    "$HOME/.config/opencode/themes"
    "$HOME/.config/rmpc/themes"
    "$HOME/.config/tridactyl/themes"
    "$HOME/.config/yazi/flavors"
    "$HOME/.config/zathura"
    "$HOME/.cache/wal"
    "$HOME/.cache/zsh"
    "$HOME/.local/state/zsh"
    "$HOME/Downloads/wallpapers"
    "$HOME/Music"
    "$HOME/Pictures"
    "$HOME/Projects"
  )
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s mkdir -p %s\n' "$C_DIM" "$C_RESET" "${dirs[*]}"
  else
    mkdir -p "${dirs[@]}"
  fi
  ok "Runtime directories ready"
}

apply_system_file() {
  local src="$SCRIPT_DIR/$1" dest="$2" mode="$3" rel backup
  [[ -f "$src" ]] || die "Missing repository file: $src"
  if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then
    ok "Unchanged: $dest"
    return 0
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    rel="${dest#/}"
    backup="$BACKUP_ROOT/system/$rel"
    if (( DRY_RUN )); then
      info "[dry-run] would back up $dest -> $backup"
    else
      ensure_backup_root
      mkdir -p "$(dirname "$backup")"
      sudo cat -- "$dest" >"$backup"
      info "Backed up $dest"
    fi
  fi
  info "Installing $dest"
  run sudo install -Dm"$mode" "$src" "$dest"
}

apply_system_dir() {
  local src="$SCRIPT_DIR/$1" dest="$2" rel backup
  if [[ -d "$dest" ]] && diff -qr "$src" "$dest" >/dev/null 2>&1; then
    ok "Unchanged: $dest"
    return 0
  fi
  if [[ -d "$dest" ]]; then
    rel="${dest#/}"
    backup="$BACKUP_ROOT/system/$rel.tar"
    if (( DRY_RUN )); then
      info "[dry-run] would back up $dest -> $backup"
    else
      ensure_backup_root
      mkdir -p "$(dirname "$backup")"
      sudo tar -C / -cf - "$rel" >"$backup"
      info "Backed up $dest"
    fi
  fi
  info "Installing $dest"
  run sudo mkdir -p "$dest"
  run sudo cp -a "$src/." "$dest/"
}

enable_service_if_pkg() {
  local pkg="$1" unit="$2"
  if ! pacman -Qq "$pkg" >/dev/null 2>&1; then
    warn "Skipping $unit ($pkg is not installed)"
    return 0
  fi
  if is_enabled "$unit"; then
    ok "Already enabled: $unit"
    return 0
  fi
  info "Enabling $unit"
  run sudo systemctl enable "$unit"
}

step_system() {
  section "System configuration"

  apply_system_file "system/zsh/zshenv" "/etc/zsh/zshenv" 644
  apply_system_file "system/sddm/theme.conf" "/etc/sddm.conf.d/theme.conf" 644
  apply_system_dir "system/sddm/orbital" "/usr/share/sddm/themes/orbital"
  apply_system_file "system/udevmon/udevmon.yaml" "/etc/udevmon.yaml" 644
  apply_system_file "system/udevmon/udevmon.service" "/etc/systemd/system/udevmon.service" 644
  apply_system_file "system/zram-generator.conf" "/etc/systemd/zram-generator.conf" 644
  run sudo systemctl daemon-reload

  info "Enabling core services..."
  enable_service_if_pkg networkmanager NetworkManager.service
  enable_service_if_pkg sddm sddm.service
  enable_service_if_pkg ufw ufw.service
  enable_service_if_pkg interception-caps2esc udevmon.service
  enable_service_if_pkg fcitx5-lotus-bin "fcitx5-lotus-server@${USER}.service"

  if pacman -Qq bluez >/dev/null 2>&1; then
    if confirm "Enable Bluetooth service?" y; then
      enable_service_if_pkg bluez bluetooth.service
    fi
  fi
  if pacman -Qq power-profiles-daemon >/dev/null 2>&1; then
    if confirm "Enable power-profiles-daemon?" y; then
      enable_service_if_pkg power-profiles-daemon power-profiles-daemon.service
    fi
  fi
  if pacman -Qq openssh >/dev/null 2>&1; then
    local ssh_default=n
    if is_enabled sshd.service; then ssh_default=y; fi
    if confirm "Enable SSH server (sshd)?" "$ssh_default"; then
      enable_service_if_pkg openssh sshd.service
    fi
  fi

  if pacman -Qq ufw >/dev/null 2>&1; then
    if confirm "Configure UFW firewall (deny incoming, allow SSH + LocalSend)?" y; then
      info "Configuring UFW rules..."
      run sudo ufw allow 22/tcp
      run sudo ufw allow 22/udp
      run sudo ufw allow 53317/tcp
      run sudo ufw allow 53317/udp
      run sudo ufw default deny incoming
      run sudo ufw default allow outgoing
      run sudo ufw --force enable
    fi
  fi

  if (( DRY_RUN )) || systemctl --user show-environment >/dev/null 2>&1; then
    run_soft systemctl --user daemon-reload
    if pacman -Qq mpd >/dev/null 2>&1 || (( DRY_RUN )); then
      run_soft systemctl --user enable mpd.service
    fi
    if pacman -Qq mpd-mpris >/dev/null 2>&1 || (( DRY_RUN )); then
      run_soft systemctl --user enable mpd-mpris.service
    fi
    if pacman -Qq pipewire >/dev/null 2>&1 || (( DRY_RUN )); then
      run_soft systemctl --user enable pipewire.socket pipewire-pulse.socket
    fi
    if pacman -Qq wireplumber >/dev/null 2>&1 || (( DRY_RUN )); then
      run_soft systemctl --user enable wireplumber.service
    fi
  else
    warn "User systemd manager unavailable; after login run: systemctl --user enable mpd mpd-mpris"
  fi
  ok "System configuration applied"
}

step_theme() {
  section "Theme"
  if [[ -f "$THEME_COLORS" && -f "$HOME/.config/gtk-3.0/matugen.css" ]] && (( ! FORCE_THEME )); then
    ok "Generated theme already present; skipping (use --force-theme to regenerate)"
    return 0
  fi
  if ! command -v matugen >/dev/null 2>&1; then
    warn "matugen is not installed; skipping theme generation."
    return 0
  fi
  if [[ ! -f "$THEME_CONFIG" ]]; then
    warn "matugen config not found at $THEME_CONFIG; skipping."
    return 0
  fi
  if (( DRY_RUN )); then
    info "[dry-run] would generate theme with matugen from the current/default wallpaper"
    return 0
  fi

  mkdir -p "$HOME/.config/quickshell/state" "$HOME/Pictures/Wallpapers"
  local state_wp="$HOME/.config/quickshell/state/wallpaper"
  local seed=""
  if [[ -f "$state_wp" ]]; then
    local saved
    saved="$(head -n 1 "$state_wp" || true)"
    if [[ -n "$saved" && -f "$saved" ]]; then
      seed="$saved"
    fi
  fi
  if [[ -z "$seed" ]]; then
    seed="$(find "$HOME/Downloads/wallpapers" "$HOME/Pictures/Wallpapers" "$HOME/Wallpapers" "$HOME/.local/share/wallpapers" \
      -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
      2>/dev/null | head -n 1 || true)"
  fi
  if [[ -z "$seed" ]]; then
    seed="$HOME/Pictures/Wallpapers/default.png"
    if command -v magick >/dev/null 2>&1; then
      info "Creating default wallpaper at $seed"
      magick -size 1920x1080 radial-gradient:'#c8bfff'-'#0b0b11' \
        -depth 8 -strip "$seed" 2>/dev/null || true
    fi
    if [[ ! -f "$seed" && -f "$HOME/.config/fastfetch/logo/klein.png" ]]; then
      seed="$HOME/.config/fastfetch/logo/klein.png"
    fi
  fi
  if [[ -z "$seed" || ! -f "$seed" ]]; then
    warn "No image available to seed the palette; skipping theme generation."
    return 0
  fi

  info "Generating color palette from $seed"
  local rc=0 log
  log="$(mktemp)"
  matugen image "$seed" -m dark -t scheme-tonal-spot \
    --config "$THEME_CONFIG" --prefer saturation >"$log" 2>&1 || rc=$?

  if [[ -s "$THEME_COLORS" ]]; then
    rm -f "$log"
    printf '%s\n' "$seed" >"$state_wp"
    [[ -f "$HOME/.config/quickshell/state/wallpaper-source" ]] ||
      printf '%s\n' auto >"$HOME/.config/quickshell/state/wallpaper-source"
    [[ -f "$HOME/.config/quickshell/state/wallpaper-scheme" ]] ||
      printf '%s\n' scheme-tonal-spot >"$HOME/.config/quickshell/state/wallpaper-scheme"
    ok "Theme generated"
  else
    warn "matugen did not produce $THEME_COLORS (exit $rc)."
    tail -n 20 "$log" >&2 || true
    rm -f "$log"
    warn "After login run: ~/.config/quickshell/scripts/theme.sh <image>"
  fi
}

save_packages() {
  local dir="$SCRIPT_DIR/packages"
  [[ -d "$dir" ]] || die "packages directory not found: $dir"
  {
    cat <<'EOF'
# Official repository packages installed explicitly.
# base, base-devel, kernel and firmware packages are not managed here.
# Intel-specific packages live in hardware-intel.txt; paru is bootstrapped by install.sh.
EOF
    pacman -Qqe | grep -vxF -f <(pacman -Qm | awk '{print $1}') | grep -Ev '^(base|base-devel|noctalia|linux-firmware|linux-zen|linux-zen-headers|intel-gpu-tools|intel-media-driver|intel-ucode|mesa|vulkan-intel)$' | LC_ALL=C sort
  } >"$dir/pacman.txt"
  {
    echo "# AUR packages. Installed with paru (bootstrapped by install.sh via paru-bin)."
    pacman -Qm | awk '{print $1}' | grep -Ev '^(paru|paru-debug)$' | LC_ALL=C sort
  } >"$dir/aur.txt"
  ok "Saved package lists to $dir"
}

banner() {
  printf '\n%s%s  Dotfiles Installer  %s\n' "$C_BOLD" "$C_MAGENTA" "$C_RESET"
  printf '%s  Arch Linux · Umbriel + Quickshell + matugen%s\n\n' "$C_DIM" "$C_RESET"
}

preflight() {
  if [[ $EUID -eq 0 ]]; then
    die "Do not run this installer as root. Run it as your regular user; sudo is used when needed."
  fi
  [[ -f /etc/arch-release ]] || die "This installer targets Arch Linux."
  command -v pacman >/dev/null 2>&1 || die "pacman not found."
  [[ -d "$SCRIPT_DIR/packages" && -d "$SCRIPT_DIR/system" ]] ||
    die "Run install.sh from the root of the dotfiles repository."

  if (( ! DRY_RUN )) && (( DO_PACKAGES || DO_SYSTEM )); then
    ensure_sudo
  fi

  local -a steps=()
  if (( DO_PACKAGES )); then steps+=("packages"); fi
  if (( DO_DOTFILES )); then steps+=("dotfiles"); fi
  if (( DO_SYSTEM )); then steps+=("system"); fi
  if (( DO_THEME )); then steps+=("theme"); fi
  TOTAL_STEPS=${#steps[@]}
  (( TOTAL_STEPS > 0 )) || die "Nothing to do; all steps are disabled."

  banner
  printf '%sPlan:%s %s\n' "$C_BOLD" "$C_RESET" "${steps[*]}"
  local mode="apply"
  if (( DRY_RUN )); then mode="dry-run"; fi
  printf '%sMode:%s %s\n' "$C_BOLD" "$C_RESET" "$mode"
  printf '%sRepo:%s %s\n' "$C_BOLD" "$C_RESET" "$SCRIPT_DIR"
  if (( ! ASSUME_YES && ! DRY_RUN )); then
    confirm "Proceed with installation?" y || {
      info "Aborted."
      exit 0
    }
  fi
}

print_summary() {
  printf '\n'
  if (( DRY_RUN )); then
    ok "Dry run complete. No changes were made."
    return 0
  fi
  ok "Installation complete."
  if [[ -d "$BACKUP_ROOT" ]]; then
    printf '  %sBackups:%s %s\n' "$C_BOLD" "$C_RESET" "$BACKUP_ROOT"
  fi
  printf '\n%sNext steps:%s\n' "$C_BOLD" "$C_RESET"
  printf '  • Reboot, then log in to the %sUmbriel%s session from SDDM.\n' "$C_BOLD" "$C_RESET"
  printf '  • Change wallpaper with Mod+W, or run: ~/.config/quickshell/scripts/theme.sh <image>\n'
  printf '  • Manage dotfiles with: dot status  /  dot pull --ff-only\n'
}

main() {
  while (($#)); do
    case "$1" in
      -y | --yes) ASSUME_YES=1 ;;
      -n | --dry-run) DRY_RUN=1 ;;
      --no-packages) DO_PACKAGES=0 ;;
      --no-dotfiles) DO_DOTFILES=0 ;;
      --no-system) DO_SYSTEM=0 ;;
      --no-theme) DO_THEME=0 ;;
      --force-theme) FORCE_THEME=1 ;;
      --remote)
        shift
        [[ $# -gt 0 ]] || die "--remote requires a URL or path"
        REMOTE_OVERRIDE="$1"
        ;;
      --remote=*) REMOTE_OVERRIDE="${1#*=}" ;;
      --save-packages)
        save_packages
        exit 0
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
  done

  preflight

  if (( DO_PACKAGES )); then step_packages; fi
  if (( DO_DOTFILES )); then step_dotfiles; fi
  if (( DO_SYSTEM )); then step_system; fi
  if (( DO_THEME )); then step_theme; fi

  print_summary
}

main "$@"
