#!/bin/bash
# Compila la versión de navegador: tools/web_build.sh <carpeta de trabajo>
# Trabaja en una copia porque las texturas se importan en Basis Universal (un solo archivo que vale para PC y móvil).
set -e
W=${1:?falta la carpeta de trabajo}; P=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$W" "$P/dist/web/pagina"
cd "$P"; tar cf - --exclude=.godot --exclude=dist --exclude=./web --exclude=__pycache__ . | tar xf - -C "$W"
cd "$W"; touch -a .; mkdir -p dist
sed -i 's#^compress/mode=2#compress/mode=4#; s#^compress/uastc_level=.*#compress/uastc_level=1#; s#^compress/rdo_quality_loss=.*#compress/rdo_quality_loss=1.0#' assets/tex/*.import assets/car/*.png.import
[ -z "$SOLO_CODIGO" ] || cp "$P/.godot/global_script_class_cache.cfg" .godot/      # las clases nuevas, sin volver a importarlo todo
[ -n "$SOLO_CODIGO" ] || godot --headless --import > import.log 2>&1 || true
[ -n "$SOLO_CODIGO" ] || grep -E "ERROR" import.log | sort | uniq -c | head -5 || true
rm -rf "$P/dist/web/paquetes"
godot --headless --script tools/web_packs.gd -- "$P/dist/web/paquetes" 2>&1 | grep -E "paquetes|ERROR|SCRIPT" | head
godot --headless --export-release Web "$P/dist/web/index.html" > export.log 2>&1
grep -E "ERROR|SCRIPT" export.log | sort | uniq -c | head -5 || true
${PY:-python3} "$P/tools/web_pack.py" "$P/dist/web" "$P/dist/web/pagina"
