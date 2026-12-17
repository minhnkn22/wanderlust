# Backup and recovery

The private repository holds the game, editable assets, GIS inputs, reference lab, documentation and test logs. The [Bush Street release](https://github.com/minhnkn22/wanderlust/releases/tag/bush-street-01) holds the playable HTML, historical source archive, recovery script, comparison exports and checksums. No Git LFS client is needed.

## Restore the game

Clone the private repository over HTTPS. Use the latest main branch for current work or check out a milestone tag for that version. Run `npm ci`, `npm run test:handling` and `npm run build` using Node 24. See [PROJECT_STATE.md](PROJECT_STATE.md) for play and test commands. To play the preserved build directly, download the release's Wanderlust.html file and open it locally.

## Recover older files

Download the five assets to one folder and run `sha256sum -c SHA256SUMS` there. Run `python3 restore-history.py` to list earlier exports. For example, `python3 restore-history.py Wanderlust-source.zip recovered.zip` writes a new ZIP and checks each retained file. Prior exports vary in scope. The history archive preserves the retained files from before Git. Older retired playable builds were already omitted. The separate review ZIP contains screenshots, videos, sound studies and comparison pages.

## Keep the backup current

At each meaningful checkpoint, review the working tree, remove sensitive material from the proposed changes, update the project state and log, run the relevant checks and commit the selected files together. Push the reviewed main branch and compare the remote commit with local HEAD. Preserve any intervening remote work. Never force-push a backup or change the repository's visibility. Use an annotated tag and the separately verified standalone build for a playable milestone. Keep the historical release assets intact. Never upload browser profiles, secrets or unrelated scratch files.
