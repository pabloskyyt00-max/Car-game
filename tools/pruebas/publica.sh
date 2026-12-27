# publica.sh "<mensaje>" : copia la página compilada al repositorio público, confirma y sube
set -e; P=/home/user/vertice/dist/web/pagina; G=/home/user/car-game
cp $P/index.html $P/index.js $P/*.worklet.js $P/portada.jpg $G/; mkdir -p $G/datos; for f in $G/datos/*; do [ -e $P/datos/$(basename $f) ] || git -C $G rm -q --cached datos/$(basename $f) 2>/dev/null && [ ! -e $P/datos/$(basename $f) ] && mv $f /tmp/claude-0/s/934942036064/scratchpad/ || true; done; cp -r $P/datos/. $G/datos/
cd $G; git add -A; git commit -q -m "$1

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01WbDawTxm12xLUfG7YSZ7xG"; git push -u origin main 2>&1 | tail -2; git log --oneline | head -2
