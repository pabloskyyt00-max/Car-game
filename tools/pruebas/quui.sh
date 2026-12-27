# quui.sh [partes…]: páginas y flujos de la quedada
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
bash $SP/chk.sh > $SP/chk.log 2>&1; grep -q "con errores: 0" $SP/chk.log || { tail -8 $SP/chk.log; exit 1; }
for k in ${@:-fichas fichas_tactil tratos pique}; do rm -rf $SP/home_q$k; mkdir -p $SP/home_q$k; (XDG_DATA_HOME=$SP/home_q$k timeout ${T:-100} godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- quedada ${k//_/ } 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use|core/io/resource|core/object/object' > $SP/ui_q$k.log; echo "fin ${PIPESTATUS[0]}" >> $SP/ui_q$k.log) & done; wait
for k in ${@:-fichas fichas_tactil tratos pique}; do echo "--- $k"; head -${L:-45} $SP/ui_q$k.log | cut -c1-210; done
