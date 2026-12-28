#!/bin/sh
# send.sh [here]: the story's page (story/page) beside Malibu's on both links, in a folder of its own: LINK/story/index.html
# The mini gets everything; the MacBook only the packed copies (publish.mjs --lean), which its server (serve.mjs) hands out. Unchanged parts (part-<hash>) are not sent again.
A=~/anka-world/tools/play/web; W=~/Wanderlust-native/work/story; M=Wanderlust-browser/page/story; cd $W || exit 1
node $A/publish.mjs page ~/Wanderlust-native/play-browser/page/story --days 0.2 || exit 1
[ "$1" = here ] && exit
node $A/publish.mjs page send --days 0 --lean || exit 1
rsync -az $A/serve.mjs $A/publish.mjs MACBOOK:Wanderlust-browser/ || { echo "not sent"; exit 1; }
ssh -o BatchMode=yes MACBOOK "mkdir -p $M; cat $M/versions.json 2>/dev/null || echo '[]'" > /tmp/there.json || { echo "not sent"; exit 1; }
# What is new begins as a copy of what it replaces, so that rsync sends the difference alone.
node -e "
const [now]=JSON.parse(fs.readFileSync('send/versions.json')),[old]=JSON.parse(fs.readFileSync('/tmp/there.json'));if(!old)process.exit()
const seed=(a,b)=>a&&a!==b&&console.log('[ -d '+a+' ] && [ ! -d '+b+' ] && cp -Rc '+a+' '+b)
seed(old.page,now.page);if(typeof old.parts==='object')for(const k in now.parts)seed(old.parts?.[k],now.parts[k])" > /tmp/seed.sh
(echo "cd $M || exit 1"; cat /tmp/seed.sh; echo true) | ssh -o BatchMode=yes MACBOOK sh || { echo "not sent"; exit 1; }
rsync -aH --no-whole-file --partial --stats --exclude /index.html --exclude /index.html.br --exclude /versions.json send/ MACBOOK:$M/ | grep -E "sent|Total transferred" || { echo "not sent"; exit 1; }
rsync -a send/versions.json send/index.html send/index.html.br MACBOOK:$M/ || exit 1
ssh -o BatchMode=yes MACBOOK "cd $M && for d in v-* parts-* part-*; do [ -d \$d ] || continue; case ' $(cd send; ls -d v-* part-* | tr '\n' ' ') ' in *\" \$d \"*) ;; *) rm -rf \$d && echo gone \$d;; esac; done; df -h / | tail -1"
echo "sent $(date)"
