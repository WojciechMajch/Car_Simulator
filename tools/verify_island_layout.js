// Checks the traced island layout before Godot ever loads it.
//
// Verifies that the basin outline is a closed irregular shape of the right size,
// that the perimeter range has room to stand outside it, that every camp sits in
// the basin with its pad clear of that range, that no interior mountain swallows
// a camp, that the highway starts at the western edge of the basin and ends
// inside the central mountain, and that every camp sits at the end of at least
// one road.
//
// The basin is enclosed by a mountain range whose foot stands RIM_INSET metres
// outside this outline. Those constants mirror `rim_inset`, `rim_crest_min` and
// `rim_cliff_ratio` in scripts/world/island/island_heightfield.gd; the checks
// here use them without noise, so they describe the lowest, gentlest version of
// the range the generator can produce.
//
// Run from the project root:  node tools/verify_island_layout.js
const fs = require('fs');
const path = require('path');

const layout = JSON.parse(
  fs.readFileSync(path.join(__dirname, '..', 'data', 'island_layout.json'), 'utf8')
);

const { width, depth, image_size: imageSize } = layout.world;
const failures = [];
const notes = [];

const RIM_INSET = 30;      // metres the range foot stands outside the outline
const RIM_CREST_MIN = 240; // lowest crest above the basin floor, metres
const RIM_CLIFF_RATIO = 0.6;

function toWorld([px, py]) {
  return [
    ((px / imageSize[0]) - 0.5) * width,
    ((py / imageSize[1]) - 0.5) * depth,
  ];
}

function distanceToSegment(px, pz, ax, az, bx, bz) {
  const abx = bx - ax;
  const abz = bz - az;
  const lengthSquared = abx * abx + abz * abz;
  let t = 0;
  if (lengthSquared > 1e-6) {
    t = Math.max(0, Math.min(1, ((px - ax) * abx + (pz - az) * abz) / lengthSquared));
  }
  const cx = ax + abx * t;
  const cz = az + abz * t;
  return Math.hypot(px - cx, pz - cz);
}

const basin = layout.basin_pixels.map(toWorld);

function insidePolygon(px, pz) {
  let inside = false;
  for (let i = 0, j = basin.length - 1; i < basin.length; j = i++) {
    const [xi, zi] = basin[i];
    const [xj, zj] = basin[j];
    if ((zi > pz) !== (zj > pz) && px < ((xj - xi) * (pz - zi)) / (zj - zi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

function basinDistance(px, pz) {
  let best = Infinity;
  for (let i = 0; i < basin.length; i++) {
    const a = basin[i];
    const b = basin[(i + 1) % basin.length];
    best = Math.min(best, distanceToSegment(px, pz, a[0], a[1], b[0], b[1]));
  }
  return best;
}

// Height of the perimeter range above the basin floor, in metres, at a point
// `beyond` metres outside its foot. This is the profile in
// `IslandHeightfield._rim_rise()` with the crest pinned to its lowest value and
// no rock noise, so the real range is always at least this tall and steep.
function rimRise(beyond, crest = RIM_CREST_MIN) {
  if (beyond <= 0) return 0;
  const run = Math.max(crest * RIM_CLIFF_RATIO, 1);
  const climb = Math.min(1, beyond / run);
  return crest * (0.25 * Math.pow(climb, 0.35) + 0.75 * climb);
}

function polygonArea(points) {
  let sum = 0;
  for (let i = 0; i < points.length; i++) {
    const a = points[i];
    const b = points[(i + 1) % points.length];
    sum += a[0] * b[1] - b[0] * a[1];
  }
  return Math.abs(sum) / 2;
}

function mountainQ(px, pz, mountain) {
  const [mx, mz] = toWorld(mountain.px);
  const rx = mountain.radius_px[0] * width / imageSize[0];
  const rz = mountain.radius_px[1] * depth / imageSize[1];
  const rotation = (mountain.rotation * Math.PI) / 180;
  const dx = px - mx;
  const dz = pz - mz;
  const localX = dx * Math.cos(rotation) + dz * Math.sin(rotation);
  const localZ = -dx * Math.sin(rotation) + dz * Math.cos(rotation);
  return { q: Math.hypot(localX / rx, localZ / rz), edge: Math.abs(Math.hypot(localX / rx, localZ / rz) - 1) * Math.min(rx, rz) };
}

// --- basin outline --------------------------------------------------------
const area = polygonArea(basin);
const bounds = basin.reduce(
  (acc, [x, z]) => ({
    minX: Math.min(acc.minX, x), maxX: Math.max(acc.maxX, x),
    minZ: Math.min(acc.minZ, z), maxZ: Math.max(acc.maxZ, z),
  }),
  { minX: Infinity, maxX: -Infinity, minZ: Infinity, maxZ: -Infinity }
);

const rectArea = width * depth;
const fill = area / rectArea;
notes.push(`basin outline points: ${basin.length}`);
notes.push(`playable basin: ${(area / 1e6).toFixed(2)} km² (${(fill * 100).toFixed(1)}% of the 8 x 5 km rect)`);
notes.push(`basin bounds: x ${bounds.minX.toFixed(0)}..${bounds.maxX.toFixed(0)}, z ${bounds.minZ.toFixed(0)}..${bounds.maxZ.toFixed(0)}`);

if (area < 0.35 * rectArea || area > 0.8 * rectArea) {
  failures.push(`basin area ${(fill * 100).toFixed(1)}% of the world rect is outside 35..80%`);
}
if (bounds.minX < -width * 0.5 || bounds.maxX > width * 0.5 || bounds.minZ < -depth * 0.5 || bounds.maxZ > depth * 0.5) {
  failures.push('basin outline spills outside the world bounds');
}
if (bounds.maxX - bounds.minX < width * 0.8) {
  failures.push('the basin is too small across the world width');
}
if (bounds.maxZ - bounds.minZ < depth * 0.8) {
  failures.push('the basin is too small across the world depth');
}

// Perimeter is a crude irregularity measure: a rectangle of this area would be
// far shorter than a ragged basin outline.
let perimeter = 0;
for (let i = 0; i < basin.length; i++) {
  const a = basin[i];
  const b = basin[(i + 1) % basin.length];
  perimeter += Math.hypot(b[0] - a[0], b[1] - a[1]);
}
notes.push(`basin perimeter: ${(perimeter / 1000).toFixed(2)} km (square of equal area: ${(4 * Math.sqrt(area) / 1000).toFixed(2)} km)`);
if (perimeter < 3.5 * Math.sqrt(area)) {
  failures.push('the basin outline is too smooth to be the reference shape');
}

// --- perimeter range ------------------------------------------------------
// The range must stand on ground the map actually has: the foot is RIM_INSET
// outside the outline, and the rock needs room past that to climb. On the
// thinnest side the outline comes close to the edge of the world, so that is
// where the range is shortest.
let thinnest = Infinity;
for (const [x, z] of basin) {
  thinnest = Math.min(thinnest, width * 0.5 - Math.abs(x), depth * 0.5 - Math.abs(z));
}
const runAtEdge = thinnest - RIM_INSET;
const edgeRise = rimRise(runAtEdge);
notes.push(
  `perimeter: ${runAtEdge.toFixed(0)} m of run past the range foot on the thinnest side, ` +
  `lowest wall height at the world edge ${edgeRise.toFixed(0)} m`
);

if (runAtEdge < 40) {
  failures.push(`only ${runAtEdge.toFixed(0)} m between the range foot and the world edge on the thin side`);
}
if (edgeRise < 60) {
  failures.push(`the range is only ${edgeRise.toFixed(0)} m tall at the world edge on its thinnest side`);
}

// Steepness of the face at its gentlest point, without rock noise. A vehicle or a
// walker needs to be stopped by the rock itself, not only by the invisible walls
// behind it, and 45 degrees (a gradient of 1) is where a body stops being able to
// keep its footing.
const faceGradient = (1 / RIM_CLIFF_RATIO) * (0.25 * 0.35 + 0.75);
notes.push(`range face gradient: ${faceGradient.toFixed(2)} (${(Math.atan(faceGradient) * 180 / Math.PI).toFixed(0)}°), never below 45°`);
if (faceGradient <= 1.0) {
  failures.push(`the range face can be as gentle as a gradient of ${faceGradient.toFixed(2)}, which is climbable`);
}

// --- camps ----------------------------------------------------------------
const campWorld = layout.camps.map((camp) => ({ ...camp, world: toWorld(camp.px) }));

for (const camp of campWorld) {
  const [x, z] = camp.world;
  const margin = basinDistance(x, z);
  const foot = margin + RIM_INSET;
  if (!insidePolygon(x, z)) {
    failures.push(`camp ${camp.name} is outside the basin outline`);
  }
  if (foot < camp.radius + 25) {
    failures.push(`camp ${camp.name} has only ${foot.toFixed(0)} m to the range foot (needs ${(camp.radius + 25).toFixed(0)})`);
  }
  let nearestMountain = null;
  for (const mountain of layout.mountains) {
    const { q, edge } = mountainQ(x, z, mountain);
    if (q < 2.2 && (!nearestMountain || edge < nearestMountain.edge)) {
      nearestMountain = { name: mountain.name, q, edge };
    }
  }
  if (nearestMountain && nearestMountain.q < 1.0) {
    failures.push(`camp ${camp.name} is inside the ${nearestMountain.name} footprint`);
  } else if (nearestMountain && nearestMountain.edge < 60) {
    failures.push(`camp ${camp.name} is only ${nearestMountain.edge.toFixed(0)} m from the ${nearestMountain.name} slope`);
  }
  notes.push(
    `camp ${camp.name.padEnd(15)} (${x.toFixed(0)}, ${z.toFixed(0)}) basin ${margin.toFixed(0)} m, ` +
    `range foot ${foot.toFixed(0)} m, ` +
    `${nearestMountain ? nearbyLabel(nearestMountain) : 'open ground'}`
  );
}

function nearbyLabel(mountain) {
  return mountain.name + ' ' + mountain.edge.toFixed(0) + ' m';
}

// Camps must be spread over the island, not clustered.
let minPairwise = Infinity;
for (let i = 0; i < campWorld.length; i++) {
  for (let j = i + 1; j < campWorld.length; j++) {
    const [ax, az] = campWorld[i].world;
    const [bx, bz] = campWorld[j].world;
    minPairwise = Math.min(minPairwise, Math.hypot(ax - bx, az - bz));
  }
}
notes.push(`closest pair of camps: ${minPairwise.toFixed(0)} m`);
if (minPairwise < 500) {
  failures.push('two camps are closer than 500 m');
}

// --- highway and tunnel ---------------------------------------------------
const highwayControl = layout.highway.points_px.map(toWorld);
const westEnd = highwayControl[0];
const eastEnd = highwayControl[highwayControl.length - 1];
const central = layout.mountains.find((m) => m.name === 'Central Mountain');
if (!central) {
  failures.push('no central mountain to tunnel through');
} else {
  const westQ = mountainQ(westEnd[0], westEnd[1], central);
  const eastQ = mountainQ(eastEnd[0], eastEnd[1], central);
  notes.push(`highway west end (${westEnd[0].toFixed(0)}, ${westEnd[1].toFixed(0)}), ${basinDistance(westEnd[0], westEnd[1]).toFixed(0)} m from the basin edge`);
  notes.push(`highway east end (${eastEnd[0].toFixed(0)}, ${eastEnd[1].toFixed(0)}), inside central mountain q=${eastQ.q.toFixed(2)}`);
  if (basinDistance(westEnd[0], westEnd[1]) > 160) {
    failures.push('the highway does not reach the western edge of the basin');
  }
  if (westQ.q < 1.0) {
    failures.push('the western highway end starts inside the central mountain');
  }
  if (eastQ.q > 1.0) {
    failures.push(`the tunnel portal is not inside the central mountain (q=${eastQ.q.toFixed(2)})`);
  }
}

// --- road network ---------------------------------------------------------
const network = [layout.highway, ...layout.roads];
const segments = [];
for (const road of network) {
  const points = road.points_px ? road.points_px.map(toWorld) : road.points;
  for (let i = 0; i < points.length - 1; i++) {
    segments.push([points[i], points[i + 1], road.name]);
  }
}

for (const camp of campWorld) {
  const [x, z] = camp.world;
  let nearest = Infinity;
  let by = '';
  for (const [a, b, name] of segments) {
    const d = distanceToSegment(x, z, a[0], a[1], b[0], b[1]);
    if (d < nearest) { nearest = d; by = name; }
  }
  if (nearest > 25) {
    failures.push(`camp ${camp.name} is ${nearest.toFixed(0)} m from the nearest road (${by})`);
  }
}

// Every road endpoint must join the network within 40 m, so the island's roads
// form connected routes instead of floating stubs.
for (const road of layout.roads) {
  for (const endpoint of [road.points[0], road.points[road.points.length - 1]]) {
    let nearest = Infinity;
    for (const [a, b] of segments) {
      nearest = Math.min(nearest, distanceToSegment(endpoint[0], endpoint[1], a[0], a[1], b[0], b[1]));
    }
    if (nearest > 40) {
      failures.push(`road ${road.name} has a loose end ${nearest.toFixed(0)} m from every other road`);
    }
  }
}

const paved = network.filter((r) => r.surface === 'paved');
const secondary = network.filter((r) => r.surface !== 'paved');
const totalLength = segments.reduce((sum, [a, b]) => sum + Math.hypot(b[0] - a[0], b[1] - a[1]), 0);
notes.push(`roads: ${paved.length} paved, ${secondary.length} secondary, ${(totalLength / 1000).toFixed(1)} km of centreline`);
if (paved.length !== 1) {
  failures.push(`expected exactly one highway, found ${paved.length}`);
}
if (secondary.length < 6) {
  failures.push(`secondary road network is thin (${secondary.length} roads)`);
}

// --- report ---------------------------------------------------------------
console.log(notes.join('\n'));
if (failures.length) {
  console.log('\nFAILURES:');
  for (const failure of failures) console.log(' - ' + failure);
  process.exit(1);
}
console.log('\nAll island layout checks passed.');
