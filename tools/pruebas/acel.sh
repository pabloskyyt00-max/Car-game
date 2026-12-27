SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
for k in "$@"; do (timeout 90 godot --headless --fixed-fps 60 res://tests/bench.tscn -- aceleracion $(cat $SP/lane$k.txt) > $SP/sw_$k.log 2>&1) & done; wait; grep -c MEDIDA $(for k in "$@"; do echo $SP/sw_$k.log; done); grep -h "MAL\|SCRIPT" $(for k in "$@"; do echo $SP/sw_$k.log; done)
