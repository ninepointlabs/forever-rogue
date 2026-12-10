# rogue-changes-poller

WoW addons can't go online, so this small Python script (standard library only)
runs on your PC, polls the public change feeds listed in
`research/data.json → change_sources`, keeps Rogue-relevant and Forever
client/build items, and writes `research/changes/Changes.lua`. Since v0.2.0 the
addon no longer has a What's new screen (it moved to the website, see
`research/TRIM-PLAN.md`); this list is the website's source.

No logins, no API keys, no secrets. Generic User-Agent.

## Run once

```sh
python3 tools/rogue-changes-poller/poller.py -v                # writes <repo>/research/changes/Changes.lua
python3 tools/rogue-changes-poller/poller.py --dry-run -v      # print only, don't save state
```

State (seen items, page-text baselines) lives in
`$XDG_STATE_HOME/forever-rogue/poller.json` (default `~/.local/state/…`).
"Page" sources (e.g. the Blizzard hotfix article that's updated in place) record
a baseline on the first run and report new Rogue-related lines after that.

## Timer (user unit, not enabled by default)

```sh
mkdir -p ~/.config/systemd/user
cp tools/rogue-changes-poller/systemd/forever-rogue-poller.{service,timer} ~/.config/systemd/user/
# edit the paths in the .service if your repo/WoW install differ
systemctl --user daemon-reload
systemctl --user start forever-rogue-poller.service     # one test run
journalctl --user -u forever-rogue-poller -n 20
systemctl --user enable --now forever-rogue-poller.timer # only when you want it scheduled
```

The output stays in the repo; nothing is written into the WoW AddOns folder.

## Tests

```sh
python3 tools/rogue-changes-poller/tests/test_poller.py -v
```
