#!/bin/bash
# Firma un .aab con la clave de subida a Google Play: tools/aab_sign.sh <juego.aab> <carpeta de la clave>   (PLAY_ALIAS: nombre de la clave dentro del almacén; «subida» si no se dice)
# Si la carpeta no tiene clave, crea una. La clave y su contraseña son del dueño del juego y nunca van al repositorio.
set -e
A=${1:?falta el .aab}; K=${2:?falta la carpeta de la clave}; mkdir -p "$K"; chmod 700 "$K"; S="$K/clave-de-subida.p12"; C="$K/CONTRASENA.txt"
if [ ! -f "$S" ]; then
	(umask 077; head -c 24 /dev/urandom | base64 | tr -d '/+=\n' > "$C")
	keytool -genkeypair -keystore "$S" -storetype PKCS12 -alias subida -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Vertice" -storepass:file "$C" > /dev/null 2>&1
	chmod 600 "$S"; echo "clave nueva en $K"
fi
jarsigner -keystore "$S" -storetype PKCS12 -storepass:file "$C" -digestalg SHA-256 -sigalg SHA256withRSA "$A" "${PLAY_ALIAS:-subida}" > /dev/null
${PY:-python3} "$(dirname "$0")/zip_tight.py" "$A"      # al firmar se vuelve a comprimir flojo
jarsigner -verify "$A" 2> /dev/null | grep -v '^$' | head -2
