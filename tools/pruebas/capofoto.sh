# capofoto.sh ids: fotos de capós abiertos
cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad; rm -f $SP/mq/capo_*
XDG_DATA_HOME=$SP/xh1 timeout 80 xvfb-run -a -s "-screen 0 960x540x24" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --fixed-fps 60 res://tests/hood_test.tscn -- foto=$1 prefijo=$SP/mq/capo > $SP/capofoto.log 2>&1
grep -E "SCRIPT|SHADER|^[a-z_]+: " $SP/capofoto.log | head -5
/opt/bl/bin/python $SP/hoja.py $SP/mq/hoja.png 800 2 $SP/mq/capo_*.png
