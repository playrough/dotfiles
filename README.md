# dotfiles

Personal Arch Linux desktop: **Umbriel** Wayland compositor, **Quickshell** shell,
**matugen** dynamic colors, and a Zsh/CLI toolset.

## Quick start (fresh Arch install)

Requirements:

- Arch Linux installed and booted, with a regular user in the `wheel` group and `sudo`
- Network access (package installation)
- `git` and `base-devel` are installed by the installer if needed

```bash
git clone https://github.com/playrough/dotfiles.git ~/dotfiles-src
cd ~/dotfiles-src
./install.sh --dry-run   # optional: preview everything
./install.sh
```

Reboot after installation and pick the **Umbriel** session in SDDM. The installer
is interactive; use `--yes` for an unattended run. If the repository is renamed,
replace the clone URL above (the installer derives the dotfiles remote from the
clone's `origin`).

## What the installer does

1. **Packages** — installs `packages/pacman.txt`, AUR packages from
   `packages/aur.txt` via `paru` (bootstrapped with `paru-bin`), and optionally
   `packages/hardware-intel.txt` (Intel microcode/GPU packages, default yes on
   Intel CPUs).
2. **Dotfiles** — creates a bare repo at `~/.dotfiles` with a sparse checkout of
   `/.config/`, backs up conflicting files to `~/.dotfiles-backup-<timestamp>/`,
   and checks out `main` into `$HOME`.
3. **System config** — installs `system/` files with backups, enables services,
   and configures UFW.
4. **Theme** — runs matugen once to generate the palette and themed app files
   from an existing wallpaper (or creates a default gradient wallpaper).

Backups of overwritten files are stored in `~/.dotfiles-backup-<timestamp>/`
(`home/` for dotfiles, `system/` for system files).

### System files managed

| Repository file | Destination |
| --- | --- |
| `system/zsh/zshenv` | `/etc/zsh/zshenv` |
| `system/sddm/theme.conf` | `/etc/sddm.conf.d/theme.conf` |
| `system/sddm/orbital/` | `/usr/share/sddm/themes/orbital/` |
| `system/udevmon/udevmon.yaml` | `/etc/udevmon.yaml` |
| `system/udevmon/udevmon.service` | `/etc/systemd/system/udevmon.service` |
| `system/zram-generator.conf` | `/etc/systemd/zram-generator.conf` |

Enabled automatically when the package is present: `NetworkManager`, `sddm`,
`ufw`, `udevmon`, `fcitx5-lotus-server@<user>`, user services `mpd`,
`mpd-mpris`, `pipewire` sockets and `wireplumber`. Bluetooth,
power-profiles-daemon and `sshd` are prompted. UFW is set to deny incoming and
allow SSH (22) and LocalSend (53317) on TCP/UDP.

Machine-specific files (`/etc/fstab`, hostname, SSH keys, Wi-Fi credentials,
kernel/firmware packages, secrets) are intentionally **not** managed.

## Options

```text
./install.sh [options]

  -y, --yes             Non-interactive; accept defaults
  -n, --dry-run         Show what would be done
      --no-packages     Skip package installation
      --no-dotfiles     Skip restoring ~/.config
      --no-system       Skip system configs, services and firewall
      --no-theme        Skip initial theme generation
      --force-theme     Regenerate the theme even if it exists
      --remote URL      Override dotfiles Git remote (URL or local path)
      --save-packages   Export installed packages to packages/*.txt and exit
  -h, --help            Show help
```

Environment variables: `DOTFILES_DIR` (default `~/.dotfiles`),
`DOTFILES_BACKUP_DIR`, `NO_COLOR`.

## Repository layout

```text
.config/       User configuration (checked out to ~/.config)
install.sh     Installer
packages/      Package lists: pacman.txt, aur.txt, hardware-intel.txt
system/        System configuration files
README.md
```

Generated matugen files and runtime/secret data are excluded by
`.config/.gitignore` and recreated by the installer or on first use. Noctalia
has been removed from this setup.

## Managing dotfiles

The shell alias from `aliases.zsh` is:

```bash
alias dot='git --git-dir=$HOME/.dotfiles --work-tree=$HOME'
```

Useful commands:

```bash
dot status
dot log --oneline -10
dot pull --ff-only                     # update dotfiles
./install.sh --no-packages --no-system # re-apply with conflict backup
```

To update the saved package lists from the current machine:

```bash
./install.sh --save-packages
```
