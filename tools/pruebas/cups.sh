SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
for k in ${@:-puntos modelo elim caza parada}; do rm -rf $SP/hc_$k; mkdir -p $SP/hc_$k; (XDG_DATA_HOME=$SP/hc_$k timeout ${T:-110} godot --headless --fixed-fps 60 res://tests/cups_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use' > $SP/cups_$k.log; echo "fin $k ${PIPESTATUS[0]}" >> $SP/cups_$k.log) & done; wait
for k in ${@:-puntos modelo elim caza parada}; do cut -c1-210 $SP/cups_$k.log | tail -${L:-45}; done
