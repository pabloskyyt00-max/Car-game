# edrive.sh "coche+motor coche+motor" "…" : cada grupo en paralelo (3 como mucho)
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; n=0
for g in "$@"; do n=$((n+1)); (timeout 100 godot --headless --fixed-fps 60 res://tests/engine_drive.tscn -- $g > $SP/edr_$n.log 2>&1) & done; wait
for i in $(seq $n); do grep -E "\+|km/h m|MAL|SCRIPT|at:|RESULT" $SP/edr_$i.log | grep -v "cleanup\|object.cpp"; done
