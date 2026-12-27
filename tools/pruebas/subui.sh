# subui.sh: los menús de la subasta, con ratón y con dedo
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
bash $SP/chk.sh > $SP/chk.log 2>&1; grep -q "con errores: 0" $SP/chk.log || { tail -8 $SP/chk.log; exit 1; }
for k in "subasta" "subasta tactil"; do n=${k// /_}; rm -rf $SP/home_$n; mkdir -p $SP/home_$n; (XDG_DATA_HOME=$SP/home_$n timeout ${T:-100} godot --headless --fixed-fps 60 res://tests/ui_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|Leaked|Dependency|PagedAllocator|still in use|core/io/resource|core/object/object' > $SP/ui_$n.log; echo "fin ${PIPESTATUS[0]}" >> $SP/ui_$n.log) & done; wait
for n in subasta subasta_tactil; do echo "--- $n"; head -${L:-45} $SP/ui_$n.log | cut -c1-210; done
