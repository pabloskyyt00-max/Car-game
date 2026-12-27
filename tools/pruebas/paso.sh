#!/bin/bash
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; $SP/net/up.sh >/dev/null
for P in ${@:-bien rechaza falso corta}; do D=$SP/net/paso_$P; rm -rf $D; mkdir -p $D/a $D/b
for r in da toma; do (XDG_DATA_HOME=$D/$r timeout 100 godot --headless --max-fps 60 res://tests/transfer_test.tscn -- rol=$r sala=$D/codigo prueba=$P "senal=ws://127.0.0.1:9000/peerjs?key=peerjs" > $D/$r.log 2>&1; echo "salida $?" >> $D/$r.log) & done; done; wait
for P in ${@:-bien rechaza falso corta}; do echo "=== $P"; grep -hE "^bien|^MAL|^fin|no hay bot|SCRIPT|res://|salida" $SP/net/paso_$P/{da,toma}.log | cut -c1-200; done
