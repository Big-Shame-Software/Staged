# Reel-pack fixtures (generated)

Built by `scripts/make-pack-fixtures.py` from Staged's bundled house reels and catalogue (chunk P2, D-0043).
Never edit these files by hand. To rebuild them:

```bash
(cd StageCore && swift build -c release --product StageRender) && python3 scripts/make-pack-fixtures.py
```

- `plan-9.stagedreel`: the good pack, trailer and summary, two stock drawings (television, saloon car).
- `house-stock.stagedreel`: a second good pack, all stock, sharing those two drawings.
- `broken/`: copies of the good pack with one fault each:

  - `symlink.stagedreel`: a drawing is a symlink.
  - `escape.stagedreel`: the trailer's reel path leaves the pack.
  - `manifest.stagedreel`: the summary reel changed after the manifest was written.
  - `spoilers.stagedreel`: the trailer is marked as giving the ending away.
  - `missing-drawing.stagedreel`: a drawing the reels use is gone from the pack.
  - `licensed-stock.stagedreel`: a stock drawing carries a licence.
  - `stock-clash.stagedreel`: a newer version whose stock television has different contents under the same id.
  - `over-cap.stagedreel`: a drawing over D-0035's 2,000,000-byte limit.
