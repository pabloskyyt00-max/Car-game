#!/bin/bash
# fotos.sh <lámina> <RES> <args foto…> [--] …: páginas en procesos paralelos (separados por --)
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice; O=$SP/ft_$1; R=$2; L=$1; shift 2; rm -rf $O; mkdir -p $O; A=(); i=0
for a in "$@" --; do if [ "$a" = -- ]; then i=$((i+1)); (XDG_DATA_HOME=$(mktemp -d) timeout 105 xvfb-run -a -s "-screen 0 ${R}x24" godot --rendering-driver opengl3 --resolution $R --audio-driver Dummy --fixed-fps 30 res://tests/ui_test.tscn -- foto $O "${A[@]}" rapido --ventana 2>&1 | grep -E "SCRIPT|captura|at: _|MAL" | head -14) & A=(); else A+=("$a"); fi; done; wait
/opt/bl/bin/python - $O $SP/$L.png <<'P'
import sys,glob,os
from PIL import Image
f=sorted(glob.glob(sys.argv[1]+'/*.png'),key=os.path.getmtime); I=[Image.open(p).convert('RGB') for p in f]; w,h=I[0].size; S=Image.new('RGB',(w*2,h*((len(I)+1)//2)))
for k,m in enumerate(I): S.paste(m,(k%2*w,k//2*h))
S.thumbnail((2000,1700)); S.save(sys.argv[2]); print([os.path.basename(p) for p in f],S.size)
P
