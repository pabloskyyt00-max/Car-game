SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
f(){ rm -rf $SP/home_eco$1; mkdir -p $SP/home_eco$1; XDG_DATA_HOME=$SP/home_eco$1 timeout 75 godot --headless res://tests/economy_test.tscn -- $2 2>&1 | grep -v -E '^$|Godot|material_|"material"|CreateJob|Jolt|leaked|still in use|cleanup|core/io/resource' > $SP/eco_$1.log; }
f t & for i in 0 1 2 3; do f $i parrillas=$i & done; wait; cat $SP/eco_[t0-3].log
