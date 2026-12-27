#!/bin/bash
# win.sh <nombre> <prefijo wine> <carrera 0|1> <carrera|paseo>   Windows (Wine) abre la sala y una copia Linux entra
SP=/tmp/claude-0/s/934942036064/scratchpad; cd $SP/win18/Vertice-0.18.0; D=$SP/net/$1; rm -rf $D; mkdir -p $D/h1; S="senal=ws://127.0.0.1:9000/peerjs?key=peerjs"
(env -u TMPDIR LANG=C.UTF-8 LC_ALL=C.UTF-8 WINEDLLOVERRIDES="dinput8=d" WINEDEBUG=-all WINEPREFIX=$2 timeout 90 /usr/lib/wine/wine64 Vertice.exe --headless --max-fps 60 -- --autoprueba red gente=2 segundos=10 carrera=$3 "$S" > $D/0.log 2>&1; echo "salida $?" >> $D/0.log) &
for i in $(seq 60); do c=$(grep -a -oP 'SALA \K[A-Z0-9]{5}(?= abierta)' $D/0.log); [ -n "$c" ] && break; sleep .5; done; printf %s "$c" > $D/codigo
(cd /home/user/vertice; XDG_DATA_HOME=$D/h1 timeout 80 godot --headless --max-fps 60 res://tests/net_test.tscn -- rol=entra sala=$D/codigo prueba=$4 gente=2 nombre=Linux registro=$D/r1.txt "$S" > $D/1.log 2>&1; echo "salida $?" >> $D/1.log) & wait
echo "== $1"; grep -a -E "AUTOP|salida" $D/0.log | cut -c1-230; grep -E "^bien|^FALLO|^mal|SCRIPT|^fin|salida" $D/1.log | cut -c1-170
