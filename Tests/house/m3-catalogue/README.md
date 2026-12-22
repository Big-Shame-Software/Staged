# M3 test catalogue

A small catalogue for Staged's vehicle tests (M3, D-0055), so they need nothing from HouseStyle's export that it doesn't have yet.

- `fixture/settings/saloon-with-windows.json`: HouseStyle's stock saloon car, unchanged except for its name and a
  `vehicle` block (FORMAT-2 §15.1): two windows, the driver in front, the door on the seam. Its far wheels (steps 4
  and 5) are re-parted `wheel-far` (§15.3).
- `fixture/settings/saloon-facing-left.json`: the same drawing mirrored, with `"faces": "left"`.
- `stock/cast/robin-the-grown-up.json`, `stock/cast/kit-the-child.json` and `stock/settings/saloon-car.json`: plain copies
  of HouseStyle's stock drawings (in `../catalogue`), so a reel naming this catalogue has people and a car with no block.

Replace the fixtures once HouseStyle's re-copy brings stock vehicles with their own blocks.
