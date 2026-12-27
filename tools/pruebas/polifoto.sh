# polifoto.sh <RES> <nombre> args… : fotos de la policía en $SP/mq/<nombre>_*.png
cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad; R=$1; N=$2; shift 2
XDG_DATA_HOME=$SP/xpf$N timeout ${T:-110} xvfb-run -a -s "-screen 0 ${R}x24" godot --rendering-driver opengl3 --resolution $R --audio-driver Dummy --fixed-fps 60 res://tests/police_shot.tscn -- salida=$SP/mq/$N "$@" > $SP/mq/$N.log 2>&1
grep -E "SCRIPT|ERROR|at: " $SP/mq/$N.log | grep -v "leaked\|RID\|Lambda\|resources still\|Dependency\|Paged" | head -${L:-6}
