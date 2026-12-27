SP=/tmp/claude-0/s/934942036064/scratchpad
r(){ n=$1; shift; bash $SP/net/runs.sh $n "$@" > $SP/net/$n.res 2>&1; }
(T=190 r a1 carrera coche=hoshiro_kanna -- elige=tarvos_vento) & (T=120 r a2 paseo -- ) & wait
(T=100 r a3 choque choques=si -- ) & (T=100 r a4 choque choques=no -- ) & wait
(T=100 r a5 sala nombre=J0 -- nombre=J0) & wait
