cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad
for i in ${@:-0 1 2}; do (XDG_DATA_HOME=$SP/xm$i timeout 58 godot --headless res://tests/meets_test.tscn -- $i > $SP/quedadas$i.log 2>&1; echo "salida $?" >> $SP/quedadas$i.log) & done; wait
for i in ${@:-0 1 2}; do grep -vE "^Godot|^$|agent-proxy" $SP/quedadas$i.log | head -${L:-45}; done
