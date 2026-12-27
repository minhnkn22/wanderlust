# [VAR=…] mac_safari.sh SECONDS: like mac.sh, in the engine of Safari
ssh -o BatchMode=yes -o ExitOnForwardFailure=yes -L 9333:127.0.0.1:9333 nm-macbook 'export PATH=/opt/homebrew/bin:$PATH; cd ~/Library/Caches/wanderlust-try/pw && (PLAYWRIGHT_BROWSERS_PATH=$PWD/browsers node node_modules/playwright-core/cli.js run-server --port 9333 --host 127.0.0.1 > said 2>&1 & echo $! > pids; sleep 170; kill $(cat pids))' &
sleep 7; CDP=ws://127.0.0.1:9333/ sh ~/Wanderlust-native/work/web/try.sh $1
ssh -o BatchMode=yes nm-macbook 'cd ~/Library/Caches/wanderlust-try/pw; kill $(cat pids) 2>/dev/null; pkill -f wanderlust-try/pw/browsers; rm -f pids; tail -3 said'; kill %1 2>/dev/null
