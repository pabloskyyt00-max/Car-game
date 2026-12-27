# gal.sh <lámina> <vistas> <ids archivo> [ancho celda] : lámina de coches en el expositor
cd /home/user/vertice; SP=/tmp/claude-0/s/934942036064/scratchpad; O=$SP/gal_$1; rm -rf $O; mkdir -p $O; mapfile -t I < $3; N=3
for k in 0 1 2; do A=(); for ((i=k;i<${#I[@]};i+=N)); do p=$(python3 -c "import json;print(json.load(open('data/vehicles/${I[$i]}.json')).get('paint',0))"); A+=("${I[$i]}:$p"); done
(XDG_DATA_HOME=$(mktemp -d) timeout 150 xvfb-run -a godot --rendering-method gl_compatibility --fixed-fps 60 --resolution 512x320 --audio-driver Dummy res://tests/gallery.tscn -- $O $2 "${A[@]}" --rapido 2>&1 | grep -E "SCRIPT|WARNING: Pi|at: _" | sort | uniq -c | head -5) & done; wait
/opt/bl/bin/python - $O $SP/$1.png ${4:-248} <<'P'
import sys,glob,os
from PIL import Image,ImageDraw
f=sorted(glob.glob(sys.argv[1]+'/*.png')); w=int(sys.argv[3]); h=w*5//8; c=1984//w; S=Image.new('RGB',(w*c,h*((len(f)+c-1)//c))); d=ImageDraw.Draw(S)
for k,p in enumerate(f): S.paste(Image.open(p).convert('RGB').resize((w,h)),(k%c*w,k//c*h)); d.text((k%c*w+4,k//c*h+3),os.path.basename(p)[:-4],fill=(255,90,0))
S.save(sys.argv[2]); print(len(f),S.size)
P
