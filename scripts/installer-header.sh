#!/bin/sh
set -eu

app_id=meridianos-de-ferro
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}
app_dir=$data_dir/$app_id
entry=$data_dir/applications/$app_id.desktop
desktop_dir=
if command -v xdg-user-dir >/dev/null 2>&1; then
    desktop_dir=$(xdg-user-dir DESKTOP)
fi
if [ -z "$desktop_dir" ] || [ "$desktop_dir" = "$HOME" ]; then
    desktop_dir=$HOME/Desktop
fi
shortcut=$desktop_dir/$app_id.desktop

owned_entry() {
    [ -f "$1" ] && grep -qx 'X-Meridianos-Installer=true' "$1"
}

case "${1:-}" in
    --help)
        printf '%s\n' 'Meridianos de Ferro · instalador Linux x86_64' \
            'Execute sem argumentos para instalar. Use --uninstall para remover o jogo e os atalhos.' \
            'O desinstalador preserva configurações e partidas.'
        exit 0
        ;;
    --uninstall)
        if owned_entry "$entry"; then
            rm -- "$entry"
        fi
        if owned_entry "$shortcut"; then
            rm -- "$shortcut"
        fi
        if [ -f "$app_dir/.instalado-por-meridianos" ]; then
            rm -f -- "$app_dir/meridianos-de-ferro.x86_64" "$app_dir/compass.svg" \
                "$app_dir/MANUAL.md" "$app_dir/.instalado-por-meridianos" \
                "$app_dir/licencas/Godot-LICENSE.txt" "$app_dir/licencas/Godot-COPYRIGHT.txt" \
                "$app_dir/licencas/LICENSE-DejaVu.txt" "$app_dir/licencas/LICENSE-Ubuntu.txt"
            rmdir "$app_dir/licencas" "$app_dir" 2>/dev/null || true
        fi
        if command -v update-desktop-database >/dev/null 2>&1 && [ -d "$data_dir/applications" ]; then
            update-desktop-database "$data_dir/applications" >/dev/null 2>&1 || true
        fi
        printf '%s\n' 'Jogo e atalhos removidos. Partidas e configurações preservadas.'
        exit 0
        ;;
    "") ;;
    *)
        printf '%s\n' 'Argumento inválido. Use --help.' >&2
        exit 2
        ;;
esac

if [ "$(uname -s):$(uname -m)" != Linux:x86_64 ]; then
    printf '%s\n' 'Este pacote exige Linux x86_64.' >&2
    exit 1
fi

for target in "$entry" "$shortcut"; do
    if [ -e "$target" ] && ! owned_entry "$target"; then
        printf 'Preservando o atalho já existente em %s.\n' "$target" >&2
        exit 1
    fi
done
if [ -e "$app_dir" ] && [ ! -f "$app_dir/.instalado-por-meridianos" ]; then
    printf 'O diretório %s já existe e não pertence ao instalador.\n' "$app_dir" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT HUP INT TERM
payload=$(awk '/^__MERIDIANOS_PAYLOAD__$/ { print NR + 1; exit }' "$0")
test -n "$payload"
tail -n "+$payload" "$0" | tar -xzf - -C "$work"
(cd "$work" && sha256sum -c --status SHA256SUMS)

mkdir -p -- "$app_dir/licencas" "$data_dir/applications" "$desktop_dir"
touch -- "$app_dir/.instalado-por-meridianos"
install -m 755 -- "$work/meridianos-de-ferro.x86_64" "$app_dir/.jogo-novo"
mv -f -- "$app_dir/.jogo-novo" "$app_dir/meridianos-de-ferro.x86_64"
install -m 644 -- "$work/compass.svg" "$work/MANUAL.md" "$app_dir/"
install -m 644 -- "$work"/licencas/*.txt "$app_dir/licencas/"

# A especificação Desktop Entry aplica duas camadas de escape na linha Exec.
exec_path=$(printf '%s' "$app_dir/meridianos-de-ferro.x86_64" | sed 's/\\/\\\\\\\\/g; s/["$`]/\\\\&/g; s/%/%%/g')
icon_path=$(printf '%s' "$app_dir/compass.svg" | sed 's/\\/\\\\/g')
cat > "$work/launcher.desktop" <<ENTRY
[Desktop Entry]
Type=Application
Name=Meridianos de Ferro
Comment=Jogo offline de estratégia territorial por turnos
Exec="$exec_path"
Icon=$icon_path
Terminal=false
Categories=Game;StrategyGame;
StartupNotify=true
X-Meridianos-Installer=true
ENTRY
if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "$work/launcher.desktop"
fi
install -m 644 -- "$work/launcher.desktop" "$entry"
install -m 755 -- "$work/launcher.desktop" "$shortcut"
if command -v gio >/dev/null 2>&1; then
    gio set -t string "$shortcut" metadata::trusted true >/dev/null 2>&1 || true
fi
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$data_dir/applications" >/dev/null 2>&1 || true
fi
printf 'Jogo instalado em %s\nAtalho criado em %s\n' "$app_dir" "$shortcut"
exit 0
__MERIDIANOS_PAYLOAD__
