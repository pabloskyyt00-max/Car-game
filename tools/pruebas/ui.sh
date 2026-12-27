#!/bin/bash
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
bash $SP/chk.sh > $SP/chk.log 2>&1; grep -q "con errores: 0" $SP/chk.log || { tail -8 $SP/chk.log; exit 1; }      # si algo no compila, no esperar al límite
L=(${@:-menus partida compra}); [[ " ${L[*]} " == *" menus "* ]] && L=(${L[@]/menus/} parte=0 parte=1 parte=2 parte=3)
for k in ${L[@]}; do rm -rf $SP/home_$k; mkdir -p $SP/home_$k; (XDG_DATA_HOME=$SP/home_$k timeout 58 godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- $([[ $k == solo=* ]] && echo ${k%_tactil} $([[ $k == *_tactil ]] && echo tactil) || echo ${k//_/ }) 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use|core/io/resource|core/object/object' > $SP/ui_$k.log; echo "fin ${PIPESTATUS[0]}" >> $SP/ui_$k.log) & done; wait
for k in ${L[@]}; do echo "--- $k"; head -60 $SP/ui_$k.log | cut -c1-220; done
