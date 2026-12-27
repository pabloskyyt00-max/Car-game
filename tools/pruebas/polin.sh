# polin.sh "prueba|args" … : como poli.sh pero solo la línea de resumen y los fallos
SP=/tmp/claude-0/s/934942036064/scratchpad; for q in "$@"; do echo "$q"; done | N=60 xargs -d '\n' bash $SP/poli.sh 2>&1 | grep -E "==|nivel [0-9] ·|FALLO|SCRIPT|gd:|m a "
