#!/bin/bash
# foto.sh <nombre> [RES|-] <args…>: modo foto; con RES, con pantalla y capturas en $SP/pf_<nombre>
SP=/tmp/claude-0/s/934942036064/scratchpad; cd ${RAIZ:-/home/user/vertice}; N=$1; R=$2; shift 2; O=$SP/pf_$N; rm -rf $O; mkdir -p $O; H=$(mktemp -d); mkdir -p $H/Pictures $H/bin; [ -n "$GALERIA" ] && { printf '#!/bin/sh\necho $HOME/Pictures\n' > $H/bin/xdg-user-dir; chmod +x $H/bin/xdg-user-dir; }; export PATH=$H/bin:$PATH
if [ "$R" = - ]; then HOME=$H XDG_DATA_HOME=$H/d timeout 100 godot --headless --max-fps 60 res://tests/photo_test.tscn -- "$@" > $O/log 2>&1
else HOME=$H XDG_DATA_HOME=$H/d timeout 115 xvfb-run -a -s "-screen 0 ${R}x24" godot --rendering-driver opengl3 --resolution $R --audio-driver Dummy --fixed-fps 30 res://tests/photo_test.tscn -- salida=$O "$@" > $O/log 2>&1; fi
echo "salida $?" >> $O/log; grep -E "^bien|^MAL|^fin|^salida [^0]|SCRIPT|res://" $O/log | cut -c1-200
