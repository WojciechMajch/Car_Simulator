// Validate the perimeter, highway and building pads before loading Godot.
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

function insidePolygon(px, pz, polygon = basin) {
  let inside = false;
  for (let i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    const [xi, zi] = polygon[i];
    const [xj, zj] = polygon[j];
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
notes.push(`playable basin: ${(area / 1e6).toFixed(2)} km² (${(fill * 100).toFixed(1)}% of the world)`);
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

// The Godot tests cover the graded spline. Check the authored controls here.
const road = layout.highway;
const points = road.points;
if (road.surface !== 'paved' || road.width < 16) {
  failures.push('expected a wide paved highway');
}
if (distanceToSegment(...points[0], ...points.at(-1), ...points.at(-1)) > 0.001 ||
    !insidePolygon(0, 0, points)) {
  failures.push('the highway must close around the centre');
}

let length = 0;
let radialMoment = 0;
const radii = [];
for (let i = 1; i < points.length; i++) {
  const [x, z] = points[i];
  const [ax, az] = points[i - 1];
  const run = Math.hypot(x - ax, z - az);
  const radius = Math.hypot((ax + x) / 2, (az + z) / 2);
  if (!insidePolygon(x, z) || basinDistance(x, z) < 400 || run < 1) {
    failures.push(`invalid highway point at ${x}, ${z}`);
  }
  length += run;
  radialMoment += run * radius;
  radii.push(radius);
}
const mean = radialMoment / length;
notes.push(`highway control polygon ${length.toFixed(0)} m, mean radius ${mean.toFixed(0)} m`);
if (Math.abs(mean - width / 4) > width * 0.04 || Math.max(...radii) - Math.min(...radii) < 900) {
  failures.push('check highway radius and inward and outward excursions');
}

const internal = layout.mountains.filter(m => insidePolygon(...toWorld(m.px), points)).length;
if (internal < 4 || layout.mountains.length - internal < 4) {
  failures.push('expected mountain ranges on both sides of the highway');
}
for (const site of layout.sites) {
  const {name, x, z, radius, kind} = site;
  if (!insidePolygon(x, z) || basinDistance(x, z) < radius) {
    failures.push(`${name} extends outside the basin`);
  }
  const offset = Math.min(...points.slice(1).map((b, i) => distanceToSegment(x, z, ...points[i], ...b)));
  if (kind === 'tunnel' ? offset > 0.01 : offset < road.width / 2 + 5) {
    failures.push(`check ${name} road clearance`);
  }
  const near = nearestRoad(x, z);
  // A sealed tunnel and a cliff end stand on the last metre of their road.
  if (kind === 'sealed_tunnel' || kind === 'cliff_end') {
    if (near.distance > 3) failures.push(`${name} is not at the end of a road`);
  } else if (kind !== 'tunnel' && near.edge < 4) {
    failures.push(`${name} stands on ${near.name}`);
  }
  if (!kind && near.edge > 120) failures.push(`${name} is ${near.edge.toFixed(0)} m from its road`);
}

// --- junkyards ------------------------------------------------------------
const shops = layout.sites.filter(site => !site.kind);
notes.push(`junkyards: ${shops.map(shop => shop.name).join(', ')}`);
if (shops.length !== 4) failures.push(`expected four junkyards, found ${shops.length}`);
shops.forEach((a, i) => shops.slice(i + 1).forEach(b => {
  if (Math.hypot(a.x - b.x, a.z - b.z) < 1500) failures.push(`${a.name} and ${b.name} are too close`);
}));

// --- secondary roads ------------------------------------------------------
// Each one must hang on the network: at least one of its ends meets another road.
// These are the control points; the splines drawn through them bow out by up to
// some 50 m, and tools/test_map.gd checks the finished ground.
function nearestRoad(px, pz, ignore = null) {
  let best = { distance: Infinity, edge: Infinity, name: '' };
  for (const other of [layout.highway, ...layout.roads]) {
    if (other === ignore) continue;
    for (let i = 1; i < other.points.length; i++) {
      const distance = distanceToSegment(px, pz, ...other.points[i - 1], ...other.points[i]);
      if (distance - other.width / 2 < best.edge) {
        best = { distance, edge: distance - other.width / 2, name: other.name };
      }
    }
  }
  return best;
}
if (layout.roads.length < 10) failures.push('expected a network of secondary roads');
for (const lesser of layout.roads) {
  const ends = [lesser.points[0], lesser.points.at(-1)].map(p => nearestRoad(...p, lesser).edge);
  if (Math.min(...ends) > 60) failures.push(`${lesser.name} does not join the network`);
  if (lesser.width >= road.width) failures.push(`${lesser.name} is as wide as the highway`);
  for (const [x, z] of lesser.points) {
    if (!insidePolygon(x, z) || basinDistance(x, z) < 30) failures.push(`${lesser.name} leaves the basin at ${x}, ${z}`);
  }
}

// --- camps ----------------------------------------------------------------
const camps = layout.camps.map(camp => {
  const [x, z] = toWorld(camp.px);
  return { ...camp, x, z };
});
if (camps.length !== 8) failures.push(`expected eight camps, found ${camps.length}`);
camps.forEach((camp, i) => {
  if (!insidePolygon(camp.x, camp.z) || basinDistance(camp.x, camp.z) < camp.radius) {
    failures.push(`camp ${camp.name} extends outside the basin`);
  }
  const near = nearestRoad(camp.x, camp.z);
  if (near.edge > camp.radius + 40) failures.push(`camp ${camp.name} is ${near.edge.toFixed(0)} m from ${near.name}`);
  for (const other of camps.slice(i + 1)) {
    if (Math.hypot(camp.x - other.x, camp.z - other.z) < 500) failures.push(`camps ${camp.name} and ${other.name} are too close`);
  }
  for (const site of layout.sites) {
    if (Math.hypot(camp.x - site.x, camp.z - site.z) < camp.radius + site.radius + 100) {
      failures.push(`camp ${camp.name} overlaps ${site.name}`);
    }
  }
});

// --- report ---------------------------------------------------------------
console.log(notes.join('\n'));
if (failures.length) {
  console.log('\nFAILURES:');
  for (const failure of failures) console.log(' - ' + failure);
  process.exit(1);
}
console.log('\nAll island layout checks passed.');
