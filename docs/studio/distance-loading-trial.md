# Trial: do other Arcades need to load from far away
- Area: map
- Needs: desktop, phone
- Do: on a test copy only, run `furnish`, read memory tags, instances, fps and draw calls at the pad and in the hall with Workspace.StreamingTargetRadius at 1024, then at 256.
- Look for: whether memory or frame time clearly drops at 256, and what breaks or vanishes across the hall. Without a clear drop, leave the setting alone.
