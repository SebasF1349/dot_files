#!/bin/bash

CONFIG_DIR="$HOME/.config"
DOT_FILES_DIR="$HOME/dot_files"
SCRIPTS_DIR="$HOME/scripts"
BACKUP_DIR="$HOME/dotfiles_backup_$(date +%Y%m%d_%H%M%S)"
FORCE_OVERWRITE=false

while getopts "f" opt; do
    case ${opt} in
    f) FORCE_OVERWRITE=true ;;
    \?)
        echo "Usage: $0 [-f]"
        exit 1
        ;;
    esac
done

mkdir -p "$SCRIPTS_DIR"

declare -A file_links=(
    ["$HOME/.bashrc"]="$DOT_FILES_DIR/bash/.bashrc"
    ["$HOME/.gitconfig"]="$DOT_FILES_DIR/git/.gitconfig"
    ["$HOME/.vimrc"]="$DOT_FILES_DIR/vim/.vimrc"
    ["$HOME/.ideavimrc"]="$DOT_FILES_DIR/ideavim/.ideavimrc"
    ["$CONFIG_DIR/starship.toml"]="$DOT_FILES_DIR/starship/starship.toml"
    ["$HOME/.xinitrc"]="$DOT_FILES_DIR/.xinitrc"
    ["$HOME/.Xresources"]="$DOT_FILES_DIR/.Xresources"
    ["$CONFIG_DIR/greenclip.toml"]="$DOT_FILES_DIR/greenclip.toml"
    ["$CONFIG_DIR/gtk-3.0/settings.ini"]="$DOT_FILES_DIR/gtk-3.0/settings.ini"
    ["$HOME/.local/share/applications/nvim.desktop"]="$DOT_FILES_DIR/applications/nvim.desktop"
    ["$HOME/.local/share/applications/scid.desktop"]="$DOT_FILES_DIR/applications/scid.desktop"
    ["$CONFIG_DIR/Thunar/uca.xml"]="$DOT_FILES_DIR/thunar/uca.xml"
    ["$SCRIPTS_DIR/install-neovim.sh"]="$DOT_FILES_DIR/install_scripts/install-neovim.sh"
    ["$SCRIPTS_DIR/install-zig.sh"]="$DOT_FILES_DIR/install_scripts/install-zig.sh"
    ["$SCRIPTS_DIR/update-home-index"]="$DOT_FILES_DIR/scripts/update-home-index"
)

# Files the apps rewrite constantly: copied once as a starting point instead of symlinked,
# so the repo only changes when you copy them back on purpose (see readme.md)
declare -A file_copies=(
    ["$CONFIG_DIR/gtk-3.0/bookmarks"]="$DOT_FILES_DIR/gtk-3.0/bookmarks"
    ["$CONFIG_DIR/gtk-3.0/gtk.css"]="$DOT_FILES_DIR/gtk-3.0/gtk.css"
    ["$CONFIG_DIR/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"]="$DOT_FILES_DIR/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"
)

declare -A dir_links=(
    ["$CONFIG_DIR/bat"]="$DOT_FILES_DIR/bat/"
    ["$CONFIG_DIR/nvim"]="$DOT_FILES_DIR/nvim/"
    ["$CONFIG_DIR/waybar"]="$DOT_FILES_DIR/waybar/"
    ["$CONFIG_DIR/sway"]="$DOT_FILES_DIR/sway/"
    ["$CONFIG_DIR/wezterm"]="$DOT_FILES_DIR/wezterm/"
    ["$CONFIG_DIR/tealdeer"]="$DOT_FILES_DIR/tealdeer/"
    ["$CONFIG_DIR/rofi"]="$DOT_FILES_DIR/rofi/"
    ["$CONFIG_DIR/wofi"]="$DOT_FILES_DIR/wofi/"
    ["$CONFIG_DIR/picom"]="$DOT_FILES_DIR/picom/"
    ["$CONFIG_DIR/dunst"]="$DOT_FILES_DIR/dunst/"
    ["$CONFIG_DIR/xdg-desktop-portal"]="$DOT_FILES_DIR/xdg-desktop-portal/"
)

declare -A hypr_dir_links=(
    ["$CONFIG_DIR/hypr"]="$DOT_FILES_DIR/hypr/"
    ["$CONFIG_DIR/hyprland-autoname-workspaces"]="$DOT_FILES_DIR/hyprland-autoname-workspaces/"
)

declare -A i3_dir_links=(
    ["$CONFIG_DIR/i3"]="$DOT_FILES_DIR/i3/"
)

_backup() {
    mkdir -p "$BACKUP_DIR"
    local base_name
    base_name=$(basename "$1")
    mv "$1" "$BACKUP_DIR/$base_name"
    echo "  → Backed up to $BACKUP_DIR/$base_name"
}

_process_link() {
    local source=${1}
    local link=${2}
    local exists=false

    mkdir -p "$(dirname "$link")"

    if [ -e "$link" ] || [ -L "$link" ]; then
        exists=true
    fi

    if [ "$FORCE_OVERWRITE" = true ]; then
        choice="l"
    else
        if [ "$exists" = true ]; then
            echo -n "Action for $link: [l]ink (overwrite), [b]ackup & link, [s]kip: "
        else
            echo -n "Action for $link: [l]ink, [s]kip: "
        fi
        read -r choice
    fi

    case "$choice" in
    b | B)
        [ "$exists" = true ] && _backup "$link"
        ln -s "$source" "$link" && echo "  ✓ Linked $link"
        ;;
    l | L)
        [ "$exists" = true ] && rm -rf "$link"
        ln -s "$source" "$link" && echo "  ✓ Linked $link"
        ;;
    s | S)
        echo "  skipped $link"
        ;;
    *)
        echo "  invalid option, skipping $link..."
        ;;
    esac
}

_process_copy() {
    local source=${1}
    local target=${2}

    mkdir -p "$(dirname "$target")"

    if [ -e "$target" ] && cmp -s "$source" "$target"; then
        echo "  = $target is up to date"
        return
    fi

    if [ "$FORCE_OVERWRITE" = true ] || [ ! -e "$target" ]; then
        choice="c"
    else
        echo -n "Action for $target (local copy differs): [c]opy (overwrite), [b]ackup & copy, [s]kip: "
        read -r choice
    fi

    case "$choice" in
    b | B | c | C)
        [[ $choice == [bB] ]] && _backup "$target"
        # xfconfd keeps settings in memory and would write its old values back
        [[ $target == */xfconf/* ]] && pkill -x xfconfd 2>/dev/null
        cp "$source" "$target" && echo "  ✓ Copied $target"
        ;;
    s | S)
        echo "  skipped $target"
        ;;
    *)
        echo "  invalid option, skipping $target..."
        ;;
    esac
}

if [ "$FORCE_OVERWRITE" = true ]; then
    echo "!!! FORCE MODE ENABLED: Overwriting existing files !!!"
else
    echo "Backup directory (if used): $BACKUP_DIR"
fi
echo "------------------------------------------------"

for i in "${!file_links[@]}"; do _process_link "${file_links[$i]}" "$i"; done
for i in "${!file_copies[@]}"; do _process_copy "${file_copies[$i]}" "$i"; done
for i in "${!dir_links[@]}"; do _process_link "${dir_links[$i]}" "$i"; done

if command -v "hyprland" >/dev/null 2>&1; then
    for i in "${!hypr_dir_links[@]}"; do _process_link "${hypr_dir_links[$i]}" "$i"; done
fi

if command -v "i3" >/dev/null 2>&1; then
    for i in "${!i3_dir_links[@]}"; do _process_link "${i3_dir_links[$i]}" "$i"; done
fi

echo -e "\nDone!"
