# 2026-12-22: characters and dialogue

- **Did:** one avatar rig and cast (`Cast`), conversations as data (`Dialogue`), server-run talks (`Npcs`), dialogue screen with camera and keys (`Talk`), animation (`Actors`), a parts cart in the hall.
- **Verified by:** mock tests (every branch of every conversation, selling by key 1, walking away), Rojo build, docs check, rendered previews of the models and the box layout.
- **Not verified:** nothing seen in Studio.
- **Surprised or went wrong:** the mock engine calls its own instance methods before a service stand-in, so `CollectionService:AddTag` and `instance:AddTag` share one function there. The tool shop prompt was opening the prizes window; fixed.
- **Docs updated:** reference/architecture, areas/ui, decisions.
