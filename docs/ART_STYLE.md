# Art Style: Flat-Shaded Low Poly Desert

One look for the whole game: flat-shaded low poly in a sunny desert, like a toy diorama. Reference images in `docs/reference/lowpoly/` are mood only. Do not copy them, and use no real brands or logos.

Preview: `docs/art/style_preview.png` (render it with `tools/render_style_preview.gd`).

## Palette

32 colours. Use only these, and nothing green-forest: the desert's greens are olive and dry. The source of truth is `scripts/art/art_palette.gd` (`ArtPalette`). `resources/art/palette.png` is generated from it by `tools/build_palette.gd`: an 8 × 4 grid of 16 px cells, index = row × 8 + column.

![palette](art/palette_swatches.png)

| # | Name | Hex | Use |
|---|------|-----|-----|
| 0 | `SAND_LIGHT` | `#f2d6aa` | flat sand, lit tops, fog |
| 1 | `SAND` | `#e7bb8b` | default ground |
| 2 | `SAND_WARM` | `#d99f6c` | dunes, tracks |
| 3 | `SAND_SHADOW` | `#b57f58` | dune shadow sides, dirt roads |
| 4 | `MESA_LIGHT` | `#e8a672` | mountain tops, lit cliffs |
| 5 | `MESA` | `#c9764a` | mountain slopes |
| 6 | `ROCK_RED` | `#a3573a` | steep rock, boulders |
| 7 | `ROCK_DARK` | `#6e3e31` | rock shadow sides, cracks |
| 8 | `SKY_HORIZON` | `#dceef7` | sky at the horizon |
| 9 | `SKY` | `#a8d4ef` | sky middle |
| 10 | `SKY_TOP` | `#6fb3e2` | sky zenith |
| 11 | `CLOUD` | `#f7f4ee` | clouds |
| 12 | `WATER_SHALLOW` | `#8fdccb` | shallow water, shore |
| 13 | `WATER` | `#4bb5b0` | water |
| 14 | `WATER_DEEP` | `#2c8590` | deep water |
| 15 | `BEACH_WET` | `#d7c29a` | wet sand at the shore |
| 16 | `DRY_GRASS` | `#d2b77a` | grass tufts, straw |
| 17 | `DRY_BUSH` | `#a39a5b` | bushes, lit leaves |
| 18 | `ACACIA` | `#7c7a44` | tree canopies |
| 19 | `CACTUS` | `#5d6e43` | cacti |
| 20 | `RUST_LIGHT` | `#c06d3e` | rust patches, light |
| 21 | `RUST` | `#8f4c31` | rust patches |
| 22 | `RUST_DARK` | `#5b392d` | rust holes, dark rust |
| 23 | `STEEL` | `#9a9894` | bare / galvanised metal |
| 24 | `WOOD_LIGHT` | `#bf8a56` | planks, crates, pallets |
| 25 | `WOOD_DARK` | `#85573a` | trunks, posts, old wood |
| 26 | `PAINT_RED` | `#d44b3a` | car paint, signs |
| 27 | `PAINT_YELLOW` | `#e9b23e` | machines, warning signs |
| 28 | `PAINT_BLUE` | `#4378a6` | car paint, barrels |
| 29 | `PAINT_CREAM` | `#f1eadb` | sign boards, trim |
| 30 | `ASPHALT` | `#5a5450` | paved roads |
| 31 | `TIRE` | `#2a2523` | tyres, near black |

## Rules

**Shading**
- Flat shading everywhere: one normal per triangle. Never smooth normals, except on wheels if they must look round.
- No photo textures, normal maps or noise textures on models.
- Colour comes from the palette only: as a vertex colour (procedural meshes), or by UV-mapping faces onto a palette cell (Blender models).
- Palette UV and vertex colour are equal: the same palette, the same shader (`use_palette` on or off), and the same result on screen. Use whichever your tool makes easier.
- `resources/art/palette.png.import` is committed on purpose, the only `.import` file in the repo: lossless, no mipmaps, no VRAM compression in 3D, so the colours stay exact. The shader samples it with nearest filtering as an sRGB colour (`source_color`). Do not change these settings.

**Material**
- Everything uses `resources/materials/lowpoly.tres` (shader `resources/shaders/lowpoly.gdshader`):
  - flat normals from screen derivatives, so meshes need no special normals;
  - `use_palette`: off takes the vertex colour, on takes the palette texture by UV;
  - `face_variation` (default 0.05): a small brightness change per face, so big areas still read as facets.
  - `snap_to_palette`: vertex colour times `tint` is moved to the nearest palette colour. Older procedural meshes with free colours use it, so they land on the palette without being rebuilt.
  - `sway_strength`: wind sway for vegetation (`foliage_wind.tres`).
- Ready-made variants: `lowpoly.tres` (plain), `lowpoly_rust.tres` (snap + rust, for wrecks, scrap and sheet metal), `vegetation_toon.tres` (snap), `foliage_wind.tres` (snap + sway). In code, `IslandMaterials.prop(color, …)` gives a tinted, snapped copy.
- Glass and lights may use their own simple materials (an unshaded colour or emission).

**Polygon density**
- Silhouette first. Readable from 30 m.
- Prop: 50–500 triangles. Tree or cactus: 60–250. Rock: 20–120. Building: 300–2000. Car: 1500–4000.
- Terrain: 12.5 m triangles on flat ground and about 37.5 m planes on slopes (`IslandHeightfield.facet_stride`), so the facets are clearly visible. Driving surfaces stay smooth: no extra edges across roads. Rock is one colour (`MESA`, `ROCK_RED` on cliffs) and the ground a few sand tones: the facets read through the light, not through colour noise.
- Round things: 5–8 sides small, 8–12 sides large. Never more than 16.

**Shape language**
- Slightly chunky proportions, chamfers as one extra face, leaning posts.
- Clutter in piles, not spread evenly.

**Rust and dirt**
- Only as coloured faces (`RUST_LIGHT`, `RUST`, `RUST_DARK`), never as a texture.
- In the shader: `rust_from_alpha = true`, and vertex alpha is the share of faces painted rust (0 = clean, 1 = all rust).
- In Blender: paint individual faces with the rust cells.

**Vegetation**
- Desert only: umbrella acacias, saguaro, barrel cacti, prickly pear, dry round bushes, grass tufts, dead trees.
- No pines, no lush green, no flowers in saturated colours.

**Water**
- Flat, slightly faceted planes: `WATER_SHALLOW` near the shore, `WATER` / `WATER_DEEP` further out, `BEACH_WET` sand at the edge.
- The island map has no open water today (the "coast" zone is a dune sea, the lakes are dry pans). The rule is for when water is added.

**Text and signs**
- World signs come from `JunkyardMeshes.sign_board()` (frame, stripe, fitted lettering); do not place loose labels.
- `Label3D` on `PAINT_CREAM` boards, dark brown or near-black letters, no real brand names.

## Light and fog

| Setting | Value |
|---|---|
| Sun colour | `#fff1dc`, energy 1.25, about 40° high |
| Sun shadows | on, blur 1.5 (soft edges) |
| Sky | gradient `SKY_TOP` → `SKY` → `SKY_HORIZON`; ground horizon `SAND_LIGHT`. Clouds are low-poly meshes in `CLOUD`, drifting slowly |
| Ambient light | warm `#f5e6d1`, 35 % from the sky, energy 0.45 (a blue ambient turns shaded sand olive) |
| Tonemap | Filmic, exposure 0.92 |
| SSAO | on, radius 1.2, intensity 1.5 |
| Fog | colour `SAND_LIGHT`, density 0.0015 (exponential), sky affect 0.15 |

## UI

Preview: `docs/art/ui_preview.png` (render it with `tools/render_ui_preview.gd`).

One theme for everything: `resources/ui/game_theme.tres`, set project-wide (`gui/theme/custom`). It is generated by `tools/build_ui_theme.gd` from `ArtPalette`; change values there, not in the `.tres`. Controls take their look from the theme and its type variations. No own `StyleBoxFlat`, font size or hex colour in UI scripts. Controls that draw themselves read the named colours and sizes: `get_theme_color(&"accent", &"UI")`, `get_theme_constant(&"slot", &"UI")`.

**Colours**

| Name | Palette | Use |
|---|---|---|
| `panel` | `TIRE`, 90 % | panels, prompts, toasts |
| `raised` | `TIRE` + 40 % `RUST_DARK`, 95 % | cards, neutral buttons, the selected slot |
| `rim` | `SAND_LIGHT`, 45 % | thin borders, separators |
| `text` | `PAINT_CREAM` | text, keycaps |
| `muted` | `BEACH_WET` | hints, slot numbers |
| `accent` | `MESA_LIGHT` | confirm button, selection, open tab, hold ring, headers |
| `dark` | `TIRE` | text on accent and keycaps |
| `info` / `warning` / `error` | `SKY` / `PAINT_YELLOW` / `PAINT_RED` | toasts, warning icons |
| `good` | `WATER` | good condition, money gained |

- Red is never used for text on a dark panel (too little contrast): use a red icon or stripe with cream text.
- Colour never carries the meaning alone: add an icon, a number or a word.
- Part condition: `good` from 30 %, `warning` below 30 %, `error` below 10 %, the same limits as the tint on the 3D parts.

**Sizes** in UI units. The base canvas is 1152 × 648 and scales with the window (stretch `canvas_items`, aspect `expand`): 1 unit is 1.1 px at 1280 × 720, 1.7 px at 1920 × 1080 and 2.2 px at 2560 × 1440. Lay out with anchors and containers, never with fixed screen positions.

| What | Size |
|---|---|
| Title (`TitleLabel`) | 24 bold |
| Header (`HeaderLabel`) | 17 bold, accent |
| Text (`Label`), buttons | 15 |
| Price (`PriceLabel`) | 16 bold |
| Hint (`HintLabel`), tooltip | 13, the smallest text (progress bar numbers 12) |
| Text straight on the world (`HudLabel`) | 17 bold, 6 dark outline |
| Radius | panel 10, control and slot 6, bar 4 |
| Border | 1; selected slot 3, drop target 2 |
| Spacing | 8 between elements, 16 to the screen edge |
| Panel padding | 16 × 14 |
| Slot / icon in it | 64 / 48 |
| Icon in a row / in the HUD | 40 / 20 |

**Type variations**
- Panels: `ChipPanel` (prompt, money), `CardPanel`, `DialogPanel`, `SlotPanel`, `SlotSelectedPanel`, `SlotTargetPanel`, `KeycapPanel`, `ToastInfoPanel`, `ToastWarningPanel`, `ToastErrorPanel`.
- Buttons: `Button` is neutral (cancel, close), `AccentButton` confirms. One accent button per view.

**HUD** (`docs/art/ui/phase1_*.png`, render them with `tools/render_hud.gd`)
- `UiKit` has the shared blocks: panel, label, keycap, badge, condition colour, and `key_name(action)`.
- Prompts below the crosshair (`InteractionPrompt`) are built from plain text: `Hold F to …`, `Press E to …`, `X  Cancel`. Four spaces, a dot and four spaces start a new row.
- Never write a key into new UI: use `UiKit.key_name(action)`. A new input action appears in the controls panel (`ControlsPanel`) on its own; list it there to give it a better name or a condition.
- Bottom left: controls. Bottom centre: hotbar or instruments. Bottom right: held item. Top centre: messages. Top right: money.

**Menus** (`docs/art/ui/phase2_*.png`, render them with `tools/render_menus.gd`)
- Title (`TitleLabel`) with a separator below, content, then `UiKit.close_row()` at the bottom right. The world behind is dimmed.
- Open and close with `UiKit.fade()`. A closing menu stays visible for a moment, so game code asks `is_open`, never `visible`. Esc closes the topmost layer.
- Slots are drawn with `UiKit.draw_slot_content()`, tooltips are written with `UiKit.tooltip()` (name, condition, price).

**Main menu** (`docs/art/ui/phase3_*.png`, render them with `tools/render_main_menu.gd`)
- The game starts in `main_menu.tscn`; Play loads `island.tscn`. The title is **M Dead Miles**, and the M is the Roman numeral for 1000: `GameLogo` draws it with serifs and a bar above and below. Never set it in a normal font.
- The background is a photo of the map. Render it again with `tools/render_menu_background.gd` when the map or the car changes.
- Settings live in `GameSettings` (`user://settings.cfg`). A new one needs a default there and a row in `SettingsPanel`.
- New engine sounds go on the `Engine` audio bus, so the engine volume reaches them.

**Font**: Godot's built-in font, titles emboldened.

## Team checklist (new model)

1. Use palette colours only, and apply `lowpoly.tres`. In Blender, UV faces onto `palette.png` cells and set `use_palette` on.
2. Flat shaded, within the triangle budget, readable silhouette.
3. Rust only as face colours.
4. Set a visibility range for small props (detail 130 m, props 320 m) and use a MultiMesh for repeats.
5. Check it in `tools/render_style_preview.gd` or in the game next to existing props.
