# cmpb.sh "ids" "ids" "ids": banco de serie comparado con lo medido, sin tocar measured.json
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; n=0
for g in "$@"; do n=$((n+1)); (timeout 100 godot --headless --fixed-fps 60 res://tests/bench.tscn -- $g > $SP/cb_$n.log 2>&1) & done; wait
/opt/bl/bin/python - $n <<'P'
import json,sys,re
S='/tmp/claude-0/s/934942036064/scratchpad/'
M=json.load(open(S+'measured_antes.json'))
for i in range(1,int(sys.argv[1])+1):
    t=open(S+'cb_%d.log'%i).read()
    for l in t.splitlines():
        if l.startswith('MAL') or 'SCRIPT' in l: print(l[:160])
        if l.startswith('MEDIDA'):
            for k,v in json.loads(l[7:]).items():
                o=M.get(k,{})
                print('%-22s'%k,' '.join('%s %s→%s'%(q,o.get(q),v.get(q)) for q in ('t_0_100','t_0_200','v_max','brake','lat_g','index')))
P
