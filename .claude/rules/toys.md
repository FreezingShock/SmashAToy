---
paths:
  - "art/**"
  - "src/shared/Toys/**"
---
# Toys

- Read `docs/reference/toy-format.md` before changing a toy or the format.
- Edit the generator in `art/source/`, regenerate, then run `lune run tests/toys`.
- A format change needs the generator, the loader (`src/shared/VoxelGrid.luau`), the tests and the format doc together.
