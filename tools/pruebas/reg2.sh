SP=/tmp/claude-0/s/934942036064/scratchpad; R=$SP/reg; rm -f $R/hechas2
s(){ n=$1; shift; "$@" > $R/$n.txt 2>&1; echo "$n" >> $R/hechas2; }
cd /home/user/vertice
s cups2 bash $SP/cups.sh resistencia bandera goma perdido
s cups3 bash $SP/cups.sh cola puntos modelo
s ai2 bash $SP/aip.sh 6 1 1 300 0 tarvos_seren_gt sierra desierto landas
(s fis sh -c 'timeout 110 godot --headless --fixed-fps 60 res://tests/physics_test.tscn 2>&1 | grep -vE "^$|Godot"') & (s rcar bash $SP/rcar.sh reglas patrocinio) & wait
s nube bash $SP/nube.sh
(s crono sh -c "SP=$SP; bash $SP/net/run.sh b1 tramo -- " ) & (s ent bash $SP/net/run.sh b2 entreno -- ) & wait
echo TODO >> $R/hechas2
