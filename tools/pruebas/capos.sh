cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad
for i in 0 1 2; do (XDG_DATA_HOME=$SP/xc$i timeout 100 godot --headless res://tests/hood_test.tscn -- de=3 parte=$i > $SP/capos$i.log 2>&1; echo "salida $?" >> $SP/capos$i.log) & done; wait
for i in 0 1 2; do grep -E "FALLO|CAPOS|SCRIPT|SHADER|at: |Se abren|tarda|salida" $SP/capos$i.log | grep -vE "Lambda|PagedAll|Dependency|cleanup|resource.cpp" | awk '!s[$0]++' | head -${L:-14}; done
