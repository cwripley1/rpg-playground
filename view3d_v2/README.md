# `view3d_v2` — Upgraded HD-2D Renderer

A drop-in replacement for `view3d/` designed to harmonize with RPG Playground's pixel-art characters while running cleanly under Godot 4.8 **GL Compatibility** on Android and desktop.

## What Changed vs `view3d/` (v1)

| Area | v1 (`view3d/`) | v2 (`view3d_v2/`) |
|---|---|---|
| **Terrain** | Flat boxes with sharp rectangular seams | Continuous mesh blended via baked world weight & AO maps (`ground_v2.gdshader`) |
| **Water** | Repeating white polka-dot pattern | Shoreline-aware depth gradient, animated foam rings, dual-scrolling Voronoi caustics, lotus lily pads & cattails (`water_v2.gdshader`) |
| **Trees** | Untextured plastic spheres & cones | Illustrated pixel-art layered broadleaf oaks, autumn accents & scalloped evergreens with breeze sway & hero dither fade |
| **Cliffs & Caves** | Lumpy low-poly brown/black spheres | Terraced stratified sandstone cliffs & basalt cavern walls with glowing magma veins & ember crystal clusters |
| **Shrine** | Grey boulder ring & flat white circle | Raised carved flagstone plaza with bronze sanctuary mosaic inlay, curb blocks, wrought-iron lanterns, octagonal dais, rune rings & **empty-until-collected** gem cradles |
| **Grass** | 26 spiky black single blades per tile | Restrained, soft upward-lit illustrated grass tufts & wildflowers |
| **Boulders & Pits** | Smooth grey icosahedrons & flat dark squares | Sculpted textured boulders & beveled stone-rimmed pits with stratified shaft walls |
| **Books & Entities** | Books tilt edge-on | Camera-safe bobbing books with warm ground glow auras, soft contact shadows & swimming ripple rings |
| **Blockers & Chests** | Tiny green spheres / box chests | Thorny berry-hedge shrub cards, glowing fractured stone gates, arched barrel-lid brass-strapped chests, pulsing iron bombs |
| **Atmosphere** | Milky exponential fog washing out colors | Crisp foreground with gentle distant-only depth fog & area-tuned moods |

## Folder Contents

- `view_3d_v2.gd` (`class_name View3DV2`): World builder, baked map generator, lighting/moods, and camera rig. Same node name (`View3D`) and API as v1 so existing tests pass unchanged.
- `sprite_mirror_v2.gd`: Upright sprite mirror with feathered contact shadows, book glow auras, and swimming ripples.
- `glade_v2.gd`: the Life Tree glade at the hub: the tree (its roots replace the inner shrine's
  ring of boulders, its leaves go from grey to green with the gems, `shaders/life_leaves_v2.gdshader`),
  ferns, mushrooms, the great stump and hollow log, light shafts and fireflies. The camera pulls
  back in the glade (`GLADE_CAMERA_OFFSET` in `view_3d_v2.gd`).
- `story_3d_v2.gd`: Maren's stone centaur statue, Kit the wisp and Corvin (story/story.gd).
- `things_3d_v2.gd`: 3D treasure chests, berry shrubs, cracked stone gates, bombs, and co-op name tags.
- `shaders/`: Six GL Compatibility shaders (`ground_v2`, `water_v2`, `foliage_v2`, `grass_v2`, `cliff_v2`, `stone_plaza_v2`).
- `textures/`: 25 crisp, seamless pixel-art textures generated deterministically by `tools/generate_v2_art.py`.

## Try Side-by-Side Right Now

`main.gd` checks `View3DV2.enabled()` before `View3D.enabled()`, so both renderers coexist safely:

```bash
# Run v2 in Godot
~/godot/godot --path . -- --view3d-v2

# Re-record v2 screenshots
xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1600x720 \
  --script tests/view3d_v2_screenshots.gd -- --view3d-v2
```

## How to Cut Over Permanently to v2

When you're ready to switch the shipped app from `view3d/` to `view3d_v2/`:

1. **In `export_presets.cfg`**, change:
   ```ini
   custom_features="view3d_v2"
   ```
   (replacing `custom_features="view3d"`).
2. **Optional cleanup** (after testing on your phone):
   - In `main.gd`, remove the `elif View3D.enabled():` branch.
   - Update `tools/test.sh` and `.github/workflows/check.yml` flags from `--view3d` to `--view3d-v2`.
   - Delete the old `view3d/` folder once you're happy with v2.

## Regenerating Textures

All 25 textures are reproducible via Python + Pillow:

```bash
python3 view3d_v2/tools/generate_v2_art.py
```

## Screenshots

- Side-by-side comparison: [`tests/screenshots/view3d_v2/compare_v1_vs_v2.png`](../tests/screenshots/view3d_v2/compare_v1_vs_v2.png)
- Individual area & feature captures live in `tests/screenshots/view3d_v2/`.
