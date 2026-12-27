# eng.sh t|0|1|2|3 : una parte
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; i=$1; [ $i = t ] && a= || a=parte=$i
rm -rf $SP/home_eng$i; mkdir -p $SP/home_eng$i; XDG_DATA_HOME=$SP/home_eng$i timeout 55 godot --headless res://tests/engine_test.tscn -- $a 2>&1 | grep -E 'OK|MAL|ERROR|at:|RESULTADO'
