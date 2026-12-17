# Bush Street historical archive

This branch preserves the standalone game, 45 older exports and the separate comparison gallery outside the working tree of main. Binary parts are ordered in 32 MiB pieces. Use the script to verify SHA-256 hashes before opening the files. Allow 2.5 GB for the checkout and recovered files in addition to Git storage.

```sh
git clone --single-branch --branch archive/bush-street-01 https://github.com/minhnkn22/wanderlust.git wanderlust-history
cd wanderlust-history
python3 reassemble.py
cd recovered
python3 restore-history.py
```

Open Wanderlust.html directly or run `python3 restore-history.py Wanderlust-source.zip recovered-source.zip` for a historical export. Current source, logs and project state are on [main](https://github.com/minhnkn22/wanderlust/tree/main).
