#!/bin/bash
# nube.sh: cuenta en la nube con tres «dispositivos», contra el Worker en local
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; D=$SP/nube/tereal; [ -n "$SIGUE" ] || rm -rf "$D"; mkdir -p $D/{e,f,comun}
(cd $SP/nube; NODE_USE_ENV_PROXY=1 exec node puente.mjs > $D/srv.log 2>&1) & S=$!; for i in $(seq 40); do grep -q escuchando $D/srv.log && break; sleep .25; done
r(){ d=${1%%_*}; U=8790; [[ $1 == *sin_red || $1 == *solo_gana ]] && U=8799; XDG_DATA_HOME=$D/$d timeout 60 godot --headless --max-fps 60 res://tests/cloud_test.tscn -- paso=$1 comun=$D/comun nube=http://127.0.0.1:$U > $D/$1.log 2>&1; echo "salida $?" >> $D/$1.log; }
for p in ${@:-e_funda f_entra e_corre f_corre f_semana e_sin_red e_vuelve f_deja e_acaba f_acaba}; do r $p; grep -hE "^bien|^MAL|^fin|^     |SCRIPT|res://|salida [^0]" $D/$p.log | cut -c1-190; grep -q '^fin.* fallos 0' $D/$p.log || { echo PARADO en $p; break; }; done
kill $S; pkill -P $S 2>/dev/null; tail -3 $D/srv.log | cut -c1-200
