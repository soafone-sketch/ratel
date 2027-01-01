#!/bin/sh
# Installe RATEL pour l'utilisateur courant et l'ajoute au menu.
# Désinstaller : ./install.sh --uninstall
set -eu

# Messages en français ou, pour les autres langues, en anglais.
say() {
    case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
        fr*) echo "$1" ;;
        *) echo "$2" ;;
    esac
}

data="${XDG_DATA_HOME:-$HOME/.local/share}"
target="$HOME/.local/opt/ratel"
desktop="$data/applications/fr.soafone.ratel.desktop"
icon="$data/icons/hicolor/512x512/apps/fr.soafone.ratel.png"

if [ "${1:-}" = "--uninstall" ]; then
    rm -rf "$target" "$desktop" "$icon"
    say "RATEL est désinstallé. Vos réglages restent dans $data/fr.soafone.ratel" \
        "RATEL has been uninstalled. Your settings are still in $data/fr.soafone.ratel"
    exit 0
fi

source=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ "$source" = "$target" ]; then
    say "Lancez ce script depuis l'archive décompressée." \
        "Run this script from the unpacked archive." >&2
    exit 1
fi
if ldd "$source/ratel" "$source"/lib/*.so 2>/dev/null | grep -q "libmpv.*not found"; then
    say "Il manque libmpv. Installez d'abord le paquet mpv (voir le README)." \
        "libmpv is missing. Install the mpv package first (see the README)." >&2
    exit 1
fi

rm -rf "$target"
mkdir -p "$target" "$(dirname "$desktop")" "$(dirname "$icon")"
cp -R "$source/." "$target/"
cp "$source/data/flutter_assets/branding/logo.png" "$icon"
cat > "$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=RATEL
Comment=Jellyfin, Navidrome and IPTV
Comment[fr]=Jellyfin, Navidrome et IPTV
Comment[de]=Jellyfin, Navidrome und IPTV
Comment[es]=Jellyfin, Navidrome e IPTV
Comment[it]=Jellyfin, Navidrome e IPTV
Comment[ar]=Jellyfin وNavidrome وIPTV
Comment[zh_CN]=Jellyfin、Navidrome 和 IPTV
Exec="$target/ratel"
Icon=fr.soafone.ratel
Categories=AudioVideo;Player;
StartupWMClass=fr.soafone.ratel
EOF
say "RATEL est installé. Vous le trouverez dans le menu des applications." \
    "RATEL is installed. You will find it in the applications menu."
