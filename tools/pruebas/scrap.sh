cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad
for i in ${@:-0 1 2 3}; do (XDG_DATA_HOME=$SP/xs$i timeout 58 godot --headless res://tests/scrap_test.tscn -- $i > $SP/scrap$i.log 2>&1; echo "salida $?" >> $SP/scrap$i.log) & done; wait
for i in ${@:-0 1 2 3}; do grep -vE "^Godot|^$|agent-proxy" $SP/scrap$i.log | head -${L:-45}; done
