SP=/tmp/claude-0/s/934942036064/scratchpad; R=$SP/reg; rm -rf $R; mkdir -p $R
s(){ n=$1; shift; "$@" > $R/$n.txt 2>&1; echo "$n" >> $R/hechas; }
s eco bash $SP/eco.sh
s scrap bash $SP/scrap.sh
s ses bash $SP/ses.sh teclado adelantar
(s duelo bash $SP/cups.sh duelo) & (s calle bash $SP/calle.sh "cuarto") & wait
s ai1 bash $SP/aip.sh 6 1 1 300 0 tarvos_seren_gt valdoria $(/opt/bl/bin/python -c "import json;d=json.load(open(\"/home/user/vertice/data/circuits.json\"));print(*[x for x in (d if isinstance(d,dict) else [c[\"id\"] for c in d]) if x!=\"valdoria\"][:3])")
s skill bash $SP/skill.sh
s ui bash $SP/ui.sh partida copa prueba
s ui2 bash $SP/ui.sh rally tramo mando
s ui3 bash $SP/ui.sh mundo entreno desguace
s ui4 bash $SP/ui.sh menus
echo TODO >> $R/hechas
