# SEAT-S test catalogue

A small catalogue for Staged's seat-point tests (SEAT-S, FORMAT-2 §20), so they need no `seats` in Staged's
`Tests/house/catalogue` copies (which stay as HouseStyle exported them, so parity is unchanged).

- `fixture/interiors/kitchen-chair.json`, `horsehair-sofa.json`, `ruler-s-seat.json` and `desk-chair.json`: the drawings in
  `../catalogue`, unchanged except for a `seats` block with HouseStyle's points (SEAT-H): one seat, two, one with `feet`
  on the throne's step, one.
- `fixture/settings/rowboat.json`: Treasure Island's rowboat (a `settings` vehicle) with three `inside` seats and `feet` on
  its floor, standing in for Caspak's lifeboat. The points are this catalogue's own estimate from the hull.
- `fixture/interiors/bunk.json`: Turk Street's bed with two seats, the second high with its feet dangling (`feet` above
  the ground, below `at`) and facing left, standing in for the ship bunk's upper bunk.
- `stock/...`: plain copies of drawings in `../catalogue` (two people, the kitchen chair with no block, and Plan 9's
  Narrator's desk, which carries no seats), so a reel naming this catalogue has people, an old-style seat and a desk.
- `fixture/interiors/front-chair.json`: the kitchen chair with a `face: front` seat, which Staged refuses until FP1 (for `--check`).
