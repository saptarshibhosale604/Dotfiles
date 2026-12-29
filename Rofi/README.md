# Rofi Configuration (Dotfiles)

Rofi launcher setup mirroring the Wofi configuration in `../Wofi/` for X11/i3 environments.

## Files

- `config.rasi` — Launcher modes, `kitty` terminal, case-insensitive matching, and theme import.
- `theme.rasi` — Catppuccin Mocha palette, layout geometry (`750px` × `400px`), and element/focus rules.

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