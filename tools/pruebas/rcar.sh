#!/bin/bash
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
bash $SP/chk.sh > $SP/chk.log 2>&1; grep -q "con errores: 0" $SP/chk.log || { tail -8 $SP/chk.log; exit 1; }      # si algo no compila, no esperar al límite
for k in ${@:-reglas patrocinio liga=0 liga=1 liga=2}; do rm -rf $SP/home_rc$k; mkdir -p $SP/home_rc$k; (XDG_DATA_HOME=$SP/home_rc$k timeout 58 godot --headless res://tests/rally_career_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use|core/io/resource' > $SP/rc_$k.log; echo "fin ${PIPESTATUS[0]}" >> $SP/rc_$k.log) & done; wait
for k in ${@:-reglas patrocinio liga=0 liga=1 liga=2}; do echo "--- $k"; cat $SP/rc_$k.log | cut -c1-240; done
