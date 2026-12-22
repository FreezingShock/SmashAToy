# 2026-12-22: safe player saves

- **Did:** moved saving to ProfileStore (session lock), added a save version with migrations, kept unknown data, added codex fields.
- **Verified by:** `lune run tests/run` with a fake data store and two server instances: takeover with and without cross-server messages, outage on load, newer save, crashed server's lock, shutdown, Studio without API access.
- **Not verified:** anything against real Roblox data stores or in Studio.
- **Surprised or went wrong:** with cross-server messages down, the old server only learns it lost the save at its next autosave, so up to one autosave period of its progress is dropped.
- **Later merges:** purchases now wait for a confirmed write (`session.save.commit`).
- **Docs updated:** gameplay card, architecture, decisions, README.
