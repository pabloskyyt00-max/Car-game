#!/bin/bash
SP=/tmp/claude-0/s/934942036064/scratchpad
curl -s -o /dev/null http://127.0.0.1:9000/ || { setsid nohup node $SP/net/server.js $SP/net/peer/node_modules/peer/dist/index.cjs > $SP/net/peer.log 2>&1 < /dev/null & sleep 1.5; }
curl -s http://127.0.0.1:9000/ | head -c 120; echo
