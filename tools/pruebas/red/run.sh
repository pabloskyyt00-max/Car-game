#!/bin/bash
# run.sh <nombre> <prueba> <args crea> -- <args entra1> -- <args entra2> …   (varias copias del juego en procesos distintos)
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
[ -n "$1" ] && [ -n "$2" ] || { echo "uso: run.sh <nombre> <prueba> …"; exit 2; }
N=$1; P=$2; shift 2; D=$SP/net/$N; rm -rf $D; mkdir -p $D
G=1; for a in "$@"; do [ "$a" = -- ] && G=$((G+1)); done
bash $SP/chk.sh > $SP/net/chk.txt 2>&1; grep -q "con errores: 0" $SP/net/chk.txt || { tail -6 $SP/net/chk.txt; exit 1; }      # si algo no compila, no esperar al límite
$SP/net/up.sh > /dev/null
i=0; rol=crea; A=()
lanza(){ mkdir -p $D/h$i; (XDG_DATA_HOME=$D/h$i timeout ${T:-110} godot --headless --max-fps 60 res://tests/net_test.tscn -- rol=$rol sala=$D/codigo prueba=$P gente=$G nombre=J$i registro=$D/r$i.txt "senal=ws://127.0.0.1:9000/peerjs?key=peerjs" "$@" > $D/$i.log 2>&1; echo "salida $?" >> $D/$i.log) & }
for a in "$@" --; do if [ "$a" = -- ]; then lanza "${A[@]}"; A=(); rol=entra; i=$((i+1)); else A+=("$a"); fi; done
wait
for k in $(seq 0 $((i-1))); do grep -v -E '^$|rtc::|LogCallback|backtrace|most recent|^ +\[[0-9]\] |Godot Engine|material_|"material"|CreateJob|Jolt|leaked|still in use|core/io/resource|core/object/object' $D/$k.log | cut -c1-230 | head -${L:-40}; done
python3 $SP/net/mide.py $D $i
