# Changelog

The window on the title screen, built from git history.

## How versions work

- One game change merged into `integration` = one version; nobody writes entries. `tools/studio/sync.sh` rebuilds the list before every Studio test, so pull requests leave the data file alone and never conflict on it.
- A major update (second number) is a pull request titled `Major: <name>`, or a row in `tools/changelog/releases.json`. `hide` there keeps internal work out of the list.
- The pull request title is what players read: write it for them.

- The history needs a full clone: `build.py` leaves the list alone in a shallow one, as in a fresh cloud container (`git fetch --unshallow`).
