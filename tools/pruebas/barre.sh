# barre.sh modo "G…" "pruebas": resultados de los pilotos de derrape con distintos ritmos, tres a la vez
SP=/tmp/claude-0/s/934942036064/scratchpad; M=$1; for g in $2; do echo $g; done | xargs -P3 -I{} bash -c "G={} P=g{}$M T=${T:-50} bash $SP/drift2.sh '$3 modo=$M' | grep puntos | cut -c6-190 | sed 's/^/G={} /'"
