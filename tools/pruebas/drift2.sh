SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; i=0
L=("$@")
for k in "${L[@]}"; do i=$((i+1)); rm -rf $SP/hd_$P$i; mkdir -p $SP/hd_$P$i; (XDG_DATA_HOME=$SP/hd_$P$i timeout ${T:-60} godot --headless --fixed-fps 60 res://tests/drift_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|Leaked|Dependency|Paged|still in use|core/io/res|core/object' > $SP/drift_$P$i.log; echo "fin ${PIPESTATUS[0]}" >> $SP/drift_$P$i.log) & done; wait
i=0; for k in "${L[@]}"; do i=$((i+1)); echo "--- $k"; cut -c1-200 $SP/drift_$P$i.log | head -40; done
