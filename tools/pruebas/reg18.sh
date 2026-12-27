# reg18.sh A|B : regresión de la 0.18 en dos carriles independientes
SP=/tmp/claude-0/s/934942036064/scratchpad; R=$SP/reg18; mkdir -p $R; cd /home/user/vertice; rm -f $R/hechas$1
s(){ n=$1; shift; t=$SECONDS; "$@" > $R/$n.txt 2>&1; echo "$n $((SECONDS-t))s" >> $R/hechas$L; }
L=$1
if [ $1 = A ]; then
s eco bash $SP/eco.sh
s scrap bash $SP/scrap.sh
s ses bash $SP/ses.sh teclado adelantar
s cups1 bash $SP/cups.sh resistencia
s cups5 env T=170 bash $SP/cups.sh elim
s cups6 bash $SP/cups.sh caza parada
s cups2 bash $SP/cups.sh bandera goma
s cups3 bash $SP/cups.sh perdido cola
s cups4 bash $SP/cups.sh puntos modelo
s fis sh -c 'timeout 110 godot --headless --fixed-fps 60 res://tests/physics_test.tscn 2>&1 | grep -vE "^$|Godot"'
s rcar bash $SP/rcar.sh reglas patrocinio
s subui bash $SP/subui.sh
s encui bash $SP/encui.sh
s polui bash $SP/polui.sh
else
s ai1 bash $SP/aip.sh 6 1 1 300 0 tarvos_seren_gt valdoria kurohane
s ai2 bash $SP/aip.sh 6 1 1 300 0 tarvos_seren_gt sierra desierto
s calle bash $SP/calle.sh "cuarto"
s drift bash $SP/drift.sh
s skill bash $SP/skill.sh
s poli1 bash $SP/poli.sh "freno" "fuga nivel=3"
s poli2 bash $SP/poli.sh "fuga nivel=1" "fuga nivel=5"
s enc bash $SP/enc.sh "cuentas"
s nube bash $SP/nube.sh
s crono sh -c "SP=$SP; bash $SP/net/run.sh b1 tramo --"
s ent bash $SP/net/run.sh b2 entreno --
fi
echo TODO >> $R/hechas$L
