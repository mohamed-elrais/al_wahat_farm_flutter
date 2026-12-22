// node --test server/inspection_route.test.mjs
//
// The same expectations as test/unit/inspections/live_inspection_routes_test.dart,
// over the same live tree positions, so the MCP server's route matches the
// app's route.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

import { planInspectionRoute, ROUTE_VERSION } from './inspection_route.mjs';

const fixture = JSON.parse(
  readFileSync(new URL('../test/fixtures/live_trees_2026_10_26.json', import.meta.url), 'utf8'),
);
const trees = fixture.map((tree) => ({
  id: tree.code,
  section_id: tree.section,
  tree_code: tree.code,
  row_number: tree.row,
  tree_number: tree.number,
  latitude: tree.lat,
  longitude: tree.lng,
  is_active: true,
}));
const byId = new Map(trees.map((tree) => [tree.id, tree]));

const plan = (code) => planInspectionRoute({ sectionId: code, sectionCode: code, trees });
const station = (route, index) => route.route.filter((item) => item.station_index === index);
const numbers = (route, index) =>
  station(route, index).map((item) => item.tree_id.split('-').at(-1));
const stationCount = (route) => new Set(route.route.map((item) => item.station_index)).size;

function meters(a, b) {
  const ta = byId.get(a.tree_id);
  const tb = byId.get(b.tree_id);
  const perDegree = 111320;
  const east =
    (ta.longitude - tb.longitude) * Math.cos((ta.latitude * Math.PI) / 180) * perDegree;
  const north = (ta.latitude - tb.latitude) * perDegree;
  return Math.sqrt(east * east + north * north);
}

const sections = ['A', 'B', 'C', 'D', 'F', 'G'];

test('every section is walked completely, as in the app', () => {
  const summary = Object.fromEntries(
    sections.map((code) => {
      const route = plan(code);
      return [code, `${route.route.length}/${stationCount(route)}/${route.route.at(-1).tree_id}`];
    }),
  );
  assert.deepEqual(summary, {
    A: '298/153/TREE-A-294',
    B: '330/176/TREE-B-309',
    C: '185/107/TREE-C-277',
    D: '303/161/TREE-D-299',
    F: '351/192/TREE-F-337',
    G: '72/36/TREE-G-385',
  });
});

test('routes meet the database rules of create_section_inspection', () => {
  for (const code of sections) {
    const route = plan(code);
    const rows = route.route;
    assert.equal(route.routeVersion, ROUTE_VERSION);
    assert.equal(rows[0].sequence_index, 1);
    assert.equal(rows[0].tree_id, route.startingTreeId);
    assert.equal(new Set(rows.map((r) => r.tree_id)).size, rows.length);
    assert.equal(new Set(rows.map((r) => r.sequence_index)).size, rows.length);
    assert.equal(new Set(rows.map((r) => `${r.station_index}/${r.side}`)).size, rows.length);
    for (const row of rows) {
      assert.ok(row.corridor_index >= 1 && row.station_index >= 1);
      assert.ok(['left', 'right', 'single'].includes(row.side));
    }
  }
});

test('two trees share a station only when they stand level', () => {
  for (const code of sections) {
    const route = plan(code);
    for (let index = 1; index <= stationCount(route); index++) {
      const items = station(route, index);
      if (items.length < 2) continue;
      assert.ok(meters(items[0], items.at(-1)) < 12, `${code} station ${index}`);
    }
  }
});

test('each aisle starts at the end nearest to where the last one ended', () => {
  for (const code of sections) {
    const route = plan(code);
    const aisles = [...new Set(route.route.map((item) => item.corridor_index))];
    for (const aisle of aisles.slice(1)) {
      const previous = route.route.findLast((item) => item.corridor_index === aisle - 1);
      const walked = route.route.filter((item) => item.corridor_index === aisle);
      assert.ok(
        meters(previous, walked[0]) <= meters(previous, walked.at(-1)) + 1,
        `${code} aisle ${aisle}`,
      );
    }
  }
});

test('Section C: row 5 alone until row 6 begins; row 13 from 299 to 277', () => {
  const route = plan('C');
  for (let index = 35; index <= 40; index++) assert.equal(numbers(route, index).length, 1);
  assert.deepEqual(numbers(route, 35), ['099']);
  assert.deepEqual(numbers(route, 40), ['104']);
  assert.deepEqual(numbers(route, 41), ['105', '128']);
  assert.deepEqual(numbers(route, 51), ['115', '138']);
  assert.deepEqual(numbers(route, 84), ['266', '243']);
  assert.deepEqual(numbers(route, 85), ['299']);
  assert.deepEqual(numbers(route, 86), ['298']);
  assert.deepEqual(numbers(route, 107), ['277']);
});

test('Section D: row 14 is paired with the east end of row 13', () => {
  const route = plan('D');
  assert.deepEqual(numbers(route, 139), ['277']);
  assert.deepEqual(new Set(numbers(route, 158)), new Set(['296', '300']));
  assert.deepEqual(new Set(numbers(route, 161)), new Set(['299', '303']));
});

test('refuses a section with a tree that has no coordinates', () => {
  const broken = trees.map((tree) =>
    tree.id === 'TREE-G-385' ? { ...tree, latitude: null } : tree,
  );
  assert.throws(
    () => planInspectionRoute({ sectionId: 'G', sectionCode: 'G', trees: broken }),
    /needs map coordinates/,
  );
});
