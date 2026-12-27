# aip.sh <coches> <dif> <vueltas> <seg máx> <clima> <coche(s)> <circuitos…>
SP=/tmp/claude-0/s/934942036064/scratchpad; N=$1 D=$2 L=$3 S=$4 W=$5 C=$6; shift 6
printf '%s\n' "$@" | xargs -P4 -I{} sh -c "T=${T:-110} bash $SP/ai.sh $N $D $L $S $W coche=$C pista={} > $SP/aip_{}.log 2>&1"; for t in "$@"; do echo "== $t"; tail -${TL:-12} $SP/aip_$t.log | cut -c1-190; done
