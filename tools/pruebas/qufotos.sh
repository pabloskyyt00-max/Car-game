# qufotos.sh <ancho>x<alto> [tactil] vista… : fotos de las páginas de la quedada, cada vista en su proceso
cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad; R=$1; shift; rm -f $SP/mq/p_*
T=; [[ $1 == tactil ]] && { T=tactil; shift; }
bash $SP/chk.sh 2>&1 | grep -q "errores: 0" || { bash $SP/chk.sh | tail -5; exit 1; }
for v in $@; do rm -rf $SP/xhq$v; mkdir -p $SP/xhq$v; (XDG_DATA_HOME=$SP/xhq$v timeout 100 xvfb-run -a -s "-screen 0 ${R}x24" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution $R --fixed-fps 60 res://tests/ui_test.tscn -- $T quedada fotos $SP/mq/p vistas=$v > $SP/qufotos_$v.log 2>&1) & done; wait
grep -hE "SCRIPT|SHADER|MAL" $SP/qufotos_*.log | sort | uniq -c | head -5; ls $SP/mq/p_* 
