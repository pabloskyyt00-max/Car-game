SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
for k in ${@:-crono boxes teclado adelantar}; do rm -rf $SP/hs_$k; mkdir -p $SP/hs_$k; (XDG_DATA_HOME=$SP/hs_$k timeout 58 godot --headless --fixed-fps 60 res://tests/session_test.tscn -- $k 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|core/|leaked|still in use' > $SP/ses_$k.log; echo "fin $k ${PIPESTATUS[0]}" >> $SP/ses_$k.log) & done; wait
for k in ${@:-crono boxes teclado adelantar}; do cat $SP/ses_$k.log | cut -c1-200; done
