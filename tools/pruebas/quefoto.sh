# quefoto.sh <RES> <sitio> <resto de args>: fotos de una quedada en $SP/mq/s<sitio>_*.png
cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad; R=$1; S=$2; shift 2
XDG_DATA_HOME=$SP/xq$S timeout ${T:-110} xvfb-run -a -s "-screen 0 ${R}x24" godot --rendering-driver opengl3 --resolution $R --audio-driver Dummy --fixed-fps 30 res://tests/meet_shot.tscn -- salida=$SP/mq/${N:-s}$S sitio=$S "$@" > $SP/mq/${N:-s}$S.log 2>&1
grep -E "SCRIPT|ERROR|at: |viaje|coches" $SP/mq/${N:-s}$S.log | grep -v "leaked\|RID\|Lambda\|resources still" | head -${L:-12}
