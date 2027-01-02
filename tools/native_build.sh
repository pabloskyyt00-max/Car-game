#!/bin/bash
# Compila Windows, Android y el proyecto de iOS: tools/native_build.sh <carpeta de trabajo> <carpeta de salida> [Windows Android iOS]
# Trabaja en una copia porque ahí los modelos se importan sin la compresión por bloques de Godot: el APK y los ZIP los comprimen enteros y quedan un 12 % más pequeños.
# PAQUETE y CODIGO (opcionales) cambian en Android el nombre interno de la app y el código de versión, sin tocar el proyecto; PLAY_KEYS y PLAY_ALIAS eligen otra clave de subida.
# iOS necesita «install_name_tool» en el PATH (sirve llvm-install-name-tool) para que la librería del multijugador se encuentre dentro de la app.
W=${1:?falta la carpeta de trabajo}; O=$(realpath -m "${2:?falta la carpeta de salida}"); shift 2; P=$(cd "$(dirname "$0")/.." && pwd); C=$W.config
mkdir -p "$W" "$C" "$O"
cp -r "${XDG_CONFIG_HOME:-$HOME/.config}/godot" "$C/"
for f in "$C"/godot/editor_settings-4*.tres; do grep -q compress_binary_resources "$f" || echo 'filesystem/on_save/compress_binary_resources = false' >> "$f"; done
export XDG_CONFIG_HOME=$C
cd "$P"; tar cf - --exclude=.godot --exclude=dist --exclude=./web --exclude=./nube --exclude=__pycache__ . | tar xf - -C "$W"
[ -z "$PAQUETE" ] || sed -i "s|^package/unique_name=.*|package/unique_name=\"$PAQUETE\"|" "$W/export_presets.cfg"
[ -z "$CODIGO" ] || sed -i "s|^version/code=.*|version/code=$CODIGO|" "$W/export_presets.cfg"
if [ ! -d "$W/.godot" ]; then cp -r "$P/.godot" "$W/"; rm -f "$W"/.godot/imported/*.scn; fi
cd "$W"; cp "$P/.godot/global_script_class_cache.cfg" .godot/
godot --headless --import > import.log 2>&1 || true
grep ERROR import.log | sort | uniq -c | head -5
${PY:-python3} "$P/tools/slim_models.py" "$W/.godot/imported"
K=$(grep -h 'export/android/debug_keystore ' "$C"/godot/editor_settings-4*.tres | tail -1 | cut -d'"' -f2)
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$K GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
for s in ${@:-Windows Android iOS}; do
	case $s in Windows) f=windows/Vertice.exe;; Android) f=android/Vertice.apk;; iOS) f=ios/Vertice.ipa;; *) echo "¿$s?"; continue;; esac
	rm -rf "$O/${f%/*}"; mkdir -p "$O/${f%/*}"
	godot --headless --export-release $s "$O/$f" > export_$s.log 2>&1; echo "$s: salida $?"
	if [ $s = Android ]; then
		${PY:-python3} "$P/tools/apk_pack.py" "$O/$f" "$W/junto.apk" && apksigner sign --ks "$K" --ks-key-alias androiddebugkey --ks-pass env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD \
			--v4-signing-enabled false --out "$O/$f" "$W/junto.apk" 2>/dev/null; echo "Android firmado: salida $?"; rm -f "$W/junto.apk" "$O/$f.idsig"
		# Paquete para Google Play: el mismo juego en .aab, firmado con la clave de subida (no la del APK). BUNDLETOOL: ruta de bundletool.jar
		if [ -n "$BUNDLETOOL" ]; then
			A="$O/android/Vertice.aab"; ${PY:-python3} "$P/tools/aab_pack.py" "$O/$f" "$A" "$BUNDLETOOL" && bash "$P/tools/aab_sign.sh" "$A" "${PLAY_KEYS:-$P/dist/play-clave}"; echo "Paquete de Play: salida $?"
		fi
	fi
	grep -E "ERROR|SCRIPT" export_$s.log | sort | uniq -c | head -5
done
