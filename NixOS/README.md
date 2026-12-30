# NixOS Configuration

This directory tracks the NixOS system configuration (`configuration.nix`) as part of the Dotfiles repo.

## Setup (Option A - Symlink)

`/etc/nixos/configuration.nix` is a symlink to `/home/ssblinux/Dotfiles/NixOS/configuration.nix`, so `sudo nixos-rebuild switch` works without extra flags.

### Manual steps (require interactive `sudo`):

1. Back up the original:
   ```bash
   sudo mv /etc/nixos/configuration.nix /etc/nixos/configuration.nix.bak
   ```

2. Create the symlink:
   ```bash
   sudo ln -s /home/ssblinux/Dotfiles/NixOS/configuration.nix /etc/nixos/configuration.nix
   ```

## Notes

- `/etc/nixos/hardware-configuration.nix` remains in `/etc/nixos/` and is **not** moved into this repo unless explicitly refactored into imports.
- For future flake migration: Nix flakes ignore untracked files in a Git repo, so keep non-flake `configuration.nix` behavior clear until migrating.