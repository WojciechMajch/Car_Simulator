# Design: Large-scale desert mesa environment

## Context

The world is three hand-placed things in `main.tscn` and one generated one:

- `Ground`: a `StaticBody3D` with a box collider `250 x 5 x 4000`, whose top face is at `y = 2.0`. It is invisible and flat.
- `Wall1`–`Wall4`: invisible boxes `250` and `4000` long, `7 m` tall, at `z = ±2000` and `x = ±124.7`.
- `DirectionalLight3D`: default white, no shadows, and an empty `WorldEnvironment` with no `Environment` resource.
- `Highway` (`scripts/world/highway.gd`): builds the road deck, exits, guardrails, median, lights, signs and urban/suburban districts from exports. It also lays a `249 m` flat strip at `surface_height = 2.01` and places buildings up to about `x = ±122`.

Nothing else exists off the road, and the car has no wheel colliders or terrain-dependent code: it is a `RigidBody3D` with a box collider, a single `apply_central_force` and a yaw-rate steering controller. That means terrain can be added as static collision without touching the vehicle.

## D-1 The desert is built around the corridor, not under the highway

**Decision:** Keep the ground box and the highway exactly as they are. Build a height field that is exactly `ground_level` (`2.0`) inside `corridor_width` (`250 m`), blends to the natural desert over `corridor_blend` (`90 m`) outside it, and omits its own quads under the highway's flat strip.

**Rationale:** Every highway, exit and district spec assumes a flat carriageway at `2.01`. Moving the highway onto terrain would rewrite `highway.gd`, invalidate the highway specs and risk the car's current feel. A flat corridor preserves all of it and still gives `375 m` of desert on each side of the widened map.

**Alternatives:** sample terrain heights along the highway and rebuild the road as a terrain-following ribbon - much larger and it changes working behaviour; dig the corridor down into the terrain - the car would climb a lip at every exit.

**Consequence to accept:** the highway is dead flat for `4 km`, with the desert rising only outside `125 m`. That reads as a highway on a plain, which is plausible, but the road itself still lacks long grades.

## D-2 Heights are a grid, not a mesh of independent shapes

**Decision:** `DesertTerrain` owns one `PackedFloat32Array` height grid at `cell_size` (`5 m`), bilinearly readable through `get_height(x, z)`, with `get_normal()`, `is_on_road()` and `get_scrub_density()` as the read API. The natural height is a pure function of `(x, z)` and the seed; tracks are carved into the grid after it is sampled.

**Rationale:** The scatter, the tracks and the road ribbons all have to agree with the collision surface exactly. If each system sampled the noise itself, a bush could float and a track could hover. One grid makes that impossible, and the bilinear read is cheap enough for tens of thousands of scatter attempts.

**Alternatives:** a `HeightMapShape3D` per chunk - the visual mesh would still be separate from the read API, and height maps are limited to power-of-two resolutions; `CSG` or mesh booleans - too slow at load and hard to keep drivable.

## D-3 Mesas are composited discs with a warped rim

**Decision:** Generate `mesa_count` discs, alternating sides, each with a radius, a top height and a noise-warped edge. Inside `mesa_plateau` (`58%`) of the radius the top is flat; out to the radius a `smoothstep` drives the cliff. A ridged noise scaled by `weight * (1 - weight)` cuts gullies into the face. Mesas are combined with `max`, and a mesa never lowers ground that is already above its top.

**Rationale:** The shape the request asks for - a flat top with a steep rocky skirt - is exactly a plateau function, and compositing by maximum lets mesas overlap into ridges and keep their flat tops. Explicit centres give the exports the request names (frequency and size) real meaning, which pure noise thresholding would not.

**Alternatives:** terraced noise - hard to keep genuinely flat on top; erosion simulation - far too slow to build at load and not more believable at this scale.

## D-4 Riverbeds are analytic meanders

**Decision:** Two beds, one per side, follow `x = base + sin(z * f + phase) * amplitude + noise(z) * 30`, `80 m` wide and `7 m` deep, subtracted before the mesas are composited. The same mask paints the sediment colour and raises the fertility for vegetation.

**Rationale:** An analytic curve is O(1) to evaluate at any point, so the colour pass and the scatter can reuse it without storing a mask; carving before the mesas means a wash disappears under a mesa instead of notching its top.

## D-5 Tracks are generated, graded and carved

**Decision:** A track is a Catmull-Rom spline through nine wandering control points from the corridor edge outward, sampled every `6 m`. Its height is the terrain under it, averaged over `±30 m`, then forward-clamped to `max_track_grade` (`14%`) so it never climbs faster than a vehicle can. It is carved into the grid as a flat bench (`half width + 1.5 m`) with a `9 m` blend, and a ribbon is drawn `4 cm` above the bench. Dirt tracks get two ruts `0.5 m` wide.

**Rationale:** Following the sampled terrain keeps the road natural; the averaging removes the noise-scale bumps a car would feel; the grade clamp is the only thing that makes every route drivable, and the bench is what stops the ribbon from clipping through the grid on a steep side.

**Alternatives:** hand-authored splines - the map is procedural and reseedable, so hand placement would have to be redone per seed; a full road-network graph with junctions - more than the first pass needs, and the tracks already meet the highway.

**Consequence to accept:** the first track of each side starts at the corridor edge, not at a proper junction: it runs onto the flat verge rather than joining the carriageway, and the guardrail means the driver reaches it through an exit.

## D-6 Vertex colours instead of textures or region meshes

**Decision:** One `StandardMaterial3D` with `vertex_color_use_as_albedo`, and a per-vertex colour mixing the palette by a patch noise, a gravel noise, height (`mesa_top_color` high up), slope (`sandstone_color` on high rock, `rock_color` lower down) and the riverbed mask. A small detail-noise shade breaks up flat areas.

**Rationale:** The project has no terrain textures, and region meshes would create the hard borders the request explicitly rules out. Vertex colour at `5 m` spacing is free, blends continuously and gives the palette the request's "gradual transition" behaviour. No UVs or triplanar mapping are needed.

**Alternatives:** tileable textures downloaded into the project - a new asset pipeline and tiling artefacts; a shader - a second shading path that would need its own tone/physics of light to sit right under the atmosphere.

## D-7 Chunks, with one trimesh collider each

**Decision:** Split the grid into `250 m` chunks; each becomes one `ArrayMesh` with explicit normals and one `StaticBody3D` holding a `ConcavePolygonShape3D`. Chunk vertex normals come from the shared grid, so the shading and the collision are watertight across seams. The corridor quads are skipped.

**Rationale:** Chunking lets the engine frustum-cull and shadows cull the far end of a `4 km` map, and keeps each physics BVH reasonable. A single `320 000`-triangle concave body would work, but would be one uncullable draw and one huge collision tree.

**Alternatives:** `HeightMapShape3D` - constrained resolutions and no visual mesh; `GridMap` tiles - visible repetition, which the request forbids.

## D-8 Scatter reads the terrain API and rejects, never corrects

**Decision:** `DesertScatter` tries random points and rejects any point inside the corridor, on a track (`is_on_road`), on too steep a slope, above/below the type's elevation band, or below its fertility threshold. Each accepted instance gets a random yaw, a scale from its export range and a tinted instance colour. Everything is a `MultiMeshInstance3D`; grass does not cast shadows.

**Rationale:** Rejecting at placement is what keeps vegetation off cliffs and roads without any per-frame work or placement lists, and the fertility field gives the regional density variation the request asks for. Instance colours vary a single low-poly mesh enough at this sparseness.

**Alternatives:** scattering first and snapping down later - floating or buried plants on slopes; a vegetation mask texture - another asset and a second source of truth.

## D-9 The atmosphere is one component on `WorldEnvironment`

**Decision:** `DesertAtmosphere` builds the `Environment` and `Sky` in code, sets fog, ACES tonemapping, a desaturated adjustment, and places `DirectionalLight3D` from `sun_elevation_degrees`/`sun_azimuth_degrees` with `SHADOW_PARALLEL_4_SPLITS` and shadows on. Warm, muted colours; no weather or time-of-day logic.

**Rationale:** The scene's `WorldEnvironment` is empty and its light has no shadows, so this change has to author both. Doing it in one script keeps the sun, the sky and the fog in one place and makes every value an export, which is the hook a later day/night system needs. Building resources in code also avoids hand-editing a large `.tscn` resource block, which is the riskiest kind of scene edit without an editor to check it.

**Alternatives:** author the `Environment` and `ProceduralSkyMaterial` as sub-resources in `main.tscn` - more opaque and error-prone here; a full day/night cycle - explicitly out of scope.

## D-10 The world widens by moving the walls

**Decision:** Move `Wall2`/`Wall4` to `x = ±499`, widen `Wall1`/`Wall3` to `1000 m`, and make all four `120 m` tall spanning `y = -40..80`, so the car cannot leave the map over a mesa.

**Rationale:** The terrain is `1000 m` wide and up to `68 m` tall; the old `7 m` walls only worked because the map was flat. Touch nothing else: the walls stay invisible and the car's physics is unchanged.

**Alternatives:** a terrain-edge skirt mesh - still needs a collider; smaller mesas that fit the old wall height - loses the scale the request asks for.

## Risks and open questions

- **Load time and memory.** Roughly `161 000` height samples with up to `30` mesa tests each, `320 000` triangles, plus about `7 000` scatter instances. No measurement is possible without Godot; if it stutters, raise `cell_size`, raise `chunk_size`, or lower the scatter counts. They are all exports.
- **The first drive is unverified.** Track grades are capped, but a track can still carve a deep bench across a mesa and the ribbon can sit awkwardly on a hard bend. Both need a playtest.
- **The highway remains flat and maintained-looking** - fresh paint, working lamps. The "abandoned" mood comes from the desert around it, not from the road.
- **No landmark buildings.** The flat pads and mesa tops are left clear for them, as requested.
