cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad
bash $SP/chk.sh > $SP/chk.log 2>&1; grep -q "con errores: 0" $SP/chk.log || { grep -v "agent-proxy\|huggingface" $SP/chk.log | tail -12; exit 1; }
for i in ${@:-0 1 2 3 4}; do (XDG_DATA_HOME=$SP/xw$i timeout ${T:-75} godot --headless --fixed-fps 120 res://tests/meet_world_test.tscn -- sitio=$i $X > $SP/quemundo$i.log 2>&1; echo "salida $?" >> $SP/quemundo$i.log) & done; wait
for i in ${@:-0 1 2 3 4}; do grep -E "==|FALLO|SITIO|SCRIPT|at: |salida|bien|cota|golpe" $SP/quemundo$i.log | grep -vE "Lambda" | awk '!s[$0]++' | head -${L:-30}; done
