SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; i=0
L=("$@"); [ $# = 0 ] && L=("recta frenada primera eslalon" "adelanta agua doscientos" "derrape horquillas ciegas trampas" "ovalo perfecta")
for k in "${L[@]}"; do i=$((i+1)); rm -rf $SP/hk_$i; mkdir -p $SP/hk_$i; (XDG_DATA_HOME=$SP/hk_$i timeout 100 godot --headless --fixed-fps 60 res://tests/skill_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use|core/io/res|core/object' > $SP/skill_$i.log; echo "fin ${PIPESTATUS[0]}" >> $SP/skill_$i.log) & done; wait
i=0; for k in "${L[@]}"; do i=$((i+1)); echo "--- $k"; cut -c1-200 $SP/skill_$i.log | head -40; done
