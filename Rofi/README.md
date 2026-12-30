# Rofi Configuration (Dotfiles)

Rofi launcher setup mirroring the Wofi configuration in `../Wofi/` for X11/i3 environments.

## Files

- `config.rasi` — Launcher modes, `kitty` terminal, case-insensitive matching, and theme import.
- `theme.rasi` — Catppuccin Mocha palette, layout geometry (`750px` × `400px`), and element/focus rules.

## Wallpaper Selector

A Rofi script-mode wallpaper selector is provided via `/home/ssblinux/Dotfiles/Scripts/rofi-wallpaper-selector.sh`.

### Usage

```bash
rofi -show wallpaper
```

### Behavior

1. Rofi launches the `wallpaper` modi and calls the script with no arguments.
2. The script scans `WALLPAPER_DIR` (default: `/home/ssblinux/Downloads/Wallpaper`) for `*.jpg`, `*.jpeg`, `*.png`, `*.webp` images and emits their relative paths to Rofi's listview.
3. Selecting an entry applies the wallpaper via `feh --bg-fill` and writes the full path to `STATE_FILE` (default: `$XDG_STATE_HOME/wallpaper/last_path`, overridable via `WALLPAPER_STATE_FILE`).
4. Rofi closes cleanly on successful apply.

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `WALLPAPER_DIR` | `/home/ssblinux/Downloads/Wallpaper` | Directory to scan for wallpaper images |
| `WALLPAPER_STATE_FILE` | `$XDG_STATE_HOME/wallpaper/last_path` | Path to store the last applied wallpaper |

### Notes

- Selections are keyed by **relative path** from `WALLPAPER_DIR`, so duplicate filenames in subdirectories do not collide.
- Existing `wallpaper-selector.sh` (random picker) and `i3status-wallpaper.sh` (i3bar toggle) remain untouched and backward compatible.

## Symlink Setup

```bash
mkdir -p ~/.config/rofi
ln -sf /home/ssblinux/Dotfiles/Rofi/config.rasi ~/.config/rofi/config.rasi
ln -sf /home/ssblinux/Dotfiles/Rofi/theme.rasi ~/.config/rofi/theme.rasi
```

## Notes vs. Wofi

* Rofi uses `.rasi` syntax rather than Wofi's INI + CSS pair.
* CSS keyframe animations (`slideIn`, `fadeIn`) are not ported.
* Verify font availability with `fc-list | grep -i inconsolata` and dry-check config parsing with `rofi -config ~/.config/rofi/config.rasi -dump-config`.