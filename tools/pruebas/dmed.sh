# dmed.sh "pruebas": cada prueba con el piloto fino y el de teclas a varios ritmos; tres procesos a la vez
SP=/tmp/claude-0/s/934942036064/scratchpad
for d in $1; do for q in ${2:-fino:5.8 fino:6.2 fino:6.6 teclas:5.5 teclas:6.2 teclas:7}; do echo "$d ${q%%:*} ${q##*:}"; done; done | xargs -P3 -L1 bash -c 'G=$2 P=m$0$1$2 T=${T:-30} bash '$SP'/drift2.sh "$0 modo=$1" | grep puntos | cut -c6-175 | sed "s/^/G=$2 /"' | sort -k2,2 -k3,3
