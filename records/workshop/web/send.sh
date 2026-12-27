# The page, unpacked, to the MacBook, from a copy that nobody rebuilds meanwhile. Later runs send only what changed.
cd ~/Wanderlust-native/work/web && rm -rf send && cp -Rc site/page send && find send -name '*.br' -delete
rsync -az --partial --inplace --delete send/ nm-macbook:Wanderlust-browser/page/; echo "sent $? $(date)"
