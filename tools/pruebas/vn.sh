SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
bash $SP/chk.sh | tail -1 | grep -q "errores: 0" || { echo NO COMPILA; exit 1; }
b(){ timeout 58 godot --headless --fixed-fps 60 res://tests/bench.tscn -- aceleracion $2 > $SP/vn$1.log 2>&1; }
(b 1 "hoshiro_oni tarvos_barchetta brennard_m12 tarvos_seren_gt hoshiro_kanna" & b 2 "tarvos_monoposto tarvos_ardea norrland_valkyr dunmore_rampart dunmore_vandal" & (T=58 bash $SP/edrive.sh "brennard_wisp+v4_20t brennard_skiff+v4_20t brennard_dunlin+v4_20t tarvos_passero+v4_11r brennard_skiff+i4_h20r hoshiro_kaze+v12_65" > $SP/vn3.log) & wait)
grep -h "MAL\|SCRIPT" $SP/vn[12].log; /opt/bl/bin/python - <<'P'
import json
S='/tmp/claude-0/s/934942036064/scratchpad/'; M=json.load(open(S+'measured_antes.json'))
for k in '12':
    for l in open(S+'vn%s.log'%k):
        if l.startswith('MEDIDA'):
            for i,v in json.loads(l[7:]).items(): print('%-18s 0-100 %s→%s  0-200 %s→%s'%(i,M[i]['t_0_100'],v['t_0_100'],M[i]['t_0_200'],v['t_0_200']))
P
grep -v "at:" $SP/vn3.log | sed 's/  */ /g'
