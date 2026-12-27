#!/bin/sh
# Starts the two streams and the browser page on the tailnet so that they go on when the session that started them ends: in a session of their own.
W=~/Wanderlust-native
for one in "wanderlust-native-stream play" "wanderlust-bixby-stream play-bixby" "wanderlust-browser play-browser"; do
  set -- $one
  /usr/bin/python3 -c 'import os,sys
if os.fork(): sys.exit()
os.setsid()
if os.fork(): os._exit(0)
log = os.open(sys.argv[1], os.O_WRONLY | os.O_CREAT | os.O_TRUNC); null = os.open("/dev/null", os.O_RDONLY)
os.dup2(null, 0); os.dup2(log, 1); os.dup2(log, 2)
os.execvp(sys.argv[2], sys.argv[2:])' "$W/$2/serve.log" dev-server run --name "$1" --ttl 604800 -- sh "$W/$2/serve.sh"
done
