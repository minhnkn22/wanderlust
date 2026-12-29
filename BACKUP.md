# Backup and recovery

The repository holds the game, editable assets, GIS inputs, reference lab, documentation and test logs. The [Bush Street archive branch](https://github.com/minhnkn22/wanderlust/tree/archive/bush-street-01) holds the playable HTML, historical source archive, recovery script, comparison exports and checksums. No Git LFS client is needed.

## Restore the game

Clone just the working branch with `git clone --single-branch --branch main https://github.com/minhnkn22/wanderlust.git`. This omits the large archive branch. Use the latest main branch for current work or check out a milestone tag for that version. Run `npm ci`, `npm run test:handling` and `npm run build` using Node 24. See [PROJECT_STATE.md](PROJECT_STATE.md) for play and test commands. To play the preserved build directly, recover Wanderlust.html as described below and open it locally.

## Recover older files

Use a separate checkout of the historical branch. The script joins ordered parts, verifies SHA-256 for each output, and leaves the current game alone.

```sh
git clone --single-branch --branch archive/bush-street-01 https://github.com/minhnkn22/wanderlust.git wanderlust-history
cd wanderlust-history
python3 reassemble.py
cd recovered
```

The reference checksums are also stored in [records/archive/SHA256SUMS](records/archive/SHA256SUMS). Run `python3 restore-history.py` to list earlier exports. For example, `python3 restore-history.py Wanderlust-source.zip recovered.zip` writes a new ZIP and checks each retained file. Prior exports vary in scope. The history archive preserves the retained files from before Git. Older retired playable builds were already omitted. The separate review ZIP contains screenshots, videos, sound studies and comparison pages.

## Keep the backup current

At each meaningful checkpoint, review the working tree, remove sensitive material from the proposed changes, update the project state and log, run the relevant checks and commit the selected files together. Push the reviewed main branch and compare the remote commit with local HEAD. Preserve any intervening remote work. Never force-push a backup. Visibility changes require explicit owner direction. Use an annotated tag and the separately verified standalone build for a playable milestone. Keep the historical branch intact and separate from main. Never upload browser profiles, secrets or unrelated scratch files.

### Checkpoint command

During public development use reviewed topic branches and pull requests. Everything pushed, including branch history, can be copied. Keep private files out of Git. The backup script deliberately rejects a public destination. Leave this check in place.

Once the repository is private again, after committing the reviewed milestone, run `npm run backup:github` in a checkout with Git and GitHub CLI access. It verifies the repository identity and private visibility, checks for a clean working tree, and pushes only a fast-forward update to main. It then reads the remote commit back. Use `npm run backup:github -- --check` for read-only verification. If the remote has moved, review and integrate those changes first. The command never stages unreviewed files. No background process is required.

For an independent local backup run `git bundle create ../Wanderlust.bundle --all` and `git bundle verify ../Wanderlust.bundle`. A bundle contains Git history. Keep a separate copy of the recovered archive files with the checksums. To restore from the bundle, clone it into a new directory, then set origin to the private HTTPS repository before syncing.

### What else lies on GitHub

- `refs/archive/t3/*` holds 43 worker branches of 18 to 22 December 2026, one commit each, and since 29 December `end-to-end-game-plan` and `end-to-end-review`, the two drafts behind `docs/end-to-end.md`. Their work was assembled into main in other commits, and until 27 December they lay on one disk only. They are not in the list of branches. `git fetch origin 'refs/archive/*:refs/archive/*'` brings them.
- [records/workshop](records/workshop/README.md) holds the scripts with which the native game is built, tested, photographed and streamed on the owner's Mac.
- Downloaded surveys and photographs stay out of Git. The road's own store is in the owner's Google Drive, and the recipes in `godot/regions` and `places/bixby` fetch the rest again.
