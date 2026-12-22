# 2026-12-22: play screen layout

- **Did:** one layout for the play screen; coins top right; drawn counter, menu tray and next-step card; pop-ups clear of window headers.
- **Verified by:** all `tests/*.luau`, the docs check, `tools/ui-preview` at 1280x720, 1024x768 touch and 844x390.
- **Not verified:** anything in Studio; the four new pictures are not uploaded.
- **Surprised or went wrong:** a tablet preview needs `TouchEnabled` set on the mock and a resize through the phone size.
- **Docs updated:** UI card and reference, architecture.
