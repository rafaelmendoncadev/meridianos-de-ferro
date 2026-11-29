#!/bin/sh
set -eu

cd -- "$(dirname -- "$0")/.."
output=dist/Instalar-Meridianos-de-Ferro-linux-x86_64.run
binary=dist/meridianos-de-ferro.x86_64
if [ ! -x "$binary" ]; then
    printf 'Exporte o jogo antes de gerar o instalador.\n' >&2
    exit 1
fi

staging=$(mktemp -d)
trap 'rm -rf -- "$staging"' EXIT HUP INT TERM
mkdir -p "$staging/licencas"
install -m 755 "$binary" "$staging/"
install -m 644 assets/compass.svg docs/MANUAL.md "$staging/"
install -m 644 assets/fonts/LICENSE-DejaVu.txt assets/fonts/LICENSE-Ubuntu.txt \
    docs/licencas/Godot-LICENSE.txt docs/licencas/Godot-COPYRIGHT.txt "$staging/licencas/"
(cd "$staging" && sha256sum meridianos-de-ferro.x86_64 compass.svg MANUAL.md licencas/*.txt > SHA256SUMS)
cat scripts/installer-header.sh > "$output.tmp"
tar -C "$staging" -czf - . >> "$output.tmp"
chmod 755 "$output.tmp"
mv -f "$output.tmp" "$output"
(cd dist && sha256sum "$(basename "$output")" meridianos-de-ferro.x86_64 > SHA256SUMS)
printf 'Instalador pronto em %s\n' "$output"
