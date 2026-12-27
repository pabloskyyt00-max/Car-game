# webq.sh <calidad> <segundos de carrera> : autoprueba en Chromium con esa calidad
SP=/tmp/claude-0/s/934942036064/scratchpad; mkdir -p $SP/wq
cd $SP/web; timeout 100 node run.js ${DIR:-/home/user/vertice/dist/web/pagina} $SP/wq/q$1_ ${3:-75} '[[4,"eval","document.getElementById(\"jugar\").click()"],[60,"shot","a"]]' "?args=--autoprueba%20--medir%20rivales=${RIV:-3}%20calidad=$1%20segundos=$2" 640x360 > $SP/wq/q$1.log 2>&1
grep -E "MEDIDA|AUTOPRUEBA|ERROR|SCRIPT" $SP/wq/q$1.log | tail -${N:-8}
