// The walking route for a section inspection, for the MCP server's
// create_section_inspection tool. A line-by-line port of the app's
// lib/features/inspections/domain/inspection_route_planner.dart (route
// version 3), so a route made through Claude is the same one the app would
// make. Keep the two in step: a change there belongs here too.
//
// Input trees: {id, section_id, tree_code, row_number, tree_number,
// latitude, longitude, is_active}. Output: the p_route rows that
// public.create_section_inspection takes.

export const ROUTE_VERSION = 3;
const BLOCK_GAP_MULTIPLIER = 3.25;

const SIDE_ORDER = { left: 0, right: 1, single: 2 };

export class InspectionRouteError extends Error {}

export function planInspectionRoute({ sectionId, sectionCode, trees }) {
  const sectionTrees = trees.filter(
    (tree) => tree.section_id === sectionId && tree.is_active !== false,
  );
  if (sectionTrees.length === 0) {
    throw new InspectionRouteError('The section has no active trees to inspect.');
  }
  if (sectionTrees.some((tree) => tree.latitude == null || tree.longitude == null)) {
    throw new InspectionRouteError('Every inspected tree needs map coordinates.');
  }
  if (sectionTrees.some((tree) => tree.row_number == null)) {
    throw new InspectionRouteError('Every inspected tree needs a source row number.');
  }

  const numbered = sectionTrees
    .map((tree) => ({ tree, number: treeCodeNumber(tree.tree_code) }))
    .filter((entry) => entry.number != null);
  const numberOne = numbered.filter((entry) => entry.number === 1).map((e) => e.tree);
  if (numberOne.length > 1 || numbered.length === 0) {
    throw new InspectionRouteError(
      `Section ${sectionCode} needs unique numbered tree codes.`,
    );
  }
  const minimumNumber = Math.min(...numbered.map((entry) => entry.number));
  const fallback = numbered
    .filter((entry) => entry.number === minimumNumber)
    .map((entry) => entry.tree);
  if (numberOne.length === 0 && fallback.length !== 1) {
    throw new InspectionRouteError(
      `Section ${sectionCode} needs one unambiguous starting tree.`,
    );
  }
  const anchor = numberOne.length > 0 ? numberOne[0] : fallback[0];

  const points = project(sectionTrees);
  let axis = dominantRowAxis(points);
  const spacing = treeSpacing(points, axis);
  const gapThreshold = spacing * BLOCK_GAP_MULTIPLIER;
  let lanes = splitPhysicalLanes(points, axis, gapThreshold);
  const anchorLanes = lanes.filter((lane) =>
    lane.points.some((point) => point.tree.id === anchor.id),
  );
  if (anchorLanes.length !== 1) {
    throw new InspectionRouteError('The starting tree is not in exactly one row.');
  }
  const anchorLane = anchorLanes[0];

  const anchorProjection = dot(
    anchorLane.points.find((point) => point.tree.id === anchor.id),
    axis,
  );
  const laneProjections = anchorLane.points.map((point) => dot(point, axis)).sort((a, b) => a - b);
  const distanceToStart = Math.abs(anchorProjection - laneProjections[0]);
  const distanceToEnd = Math.abs(laneProjections[laneProjections.length - 1] - anchorProjection);
  if (distanceToEnd < distanceToStart) axis = negate(axis);

  lanes = walkingLaneOrder(lanes, anchorLane);

  const route = [];
  let sequence = 1;
  let station = 1;
  let direction = axis;
  let lastTree = null;
  for (let laneIndex = 0; laneIndex < lanes.length; laneIndex += 2) {
    const corridor = Math.floor(laneIndex / 2) + 1;
    const firstLane = lanes[laneIndex];
    const secondLane = laneIndex + 1 < lanes.length ? lanes[laneIndex + 1] : null;
    if (lastTree != null) {
      direction = negate(direction);
      const corridorPoints = [...firstLane.points, ...(secondLane?.points ?? [])];
      const ordered = sorted(corridorPoints, direction);
      if (
        distance(ordered[ordered.length - 1], lastTree) <
        distance(ordered[0], lastTree) - spacing
      ) {
        direction = negate(direction);
      }
    }
    const first = sorted(firstLane.points, direction);
    const second = secondLane == null ? [] : sorted(secondLane.points, direction);

    const firstSide = secondLane == null ? 'single' : sideForLane(firstLane, secondLane, direction);
    const secondSide = secondLane == null ? null : firstSide === 'left' ? 'right' : 'left';

    let pairs = levelPairs(first, second, direction, spacing / 2);
    if (
      station === 1 &&
      pairs[0].first?.tree.id !== anchor.id &&
      pairs[0].second?.tree.id !== anchor.id
    ) {
      pairs = indexPairs(first, second);
    }

    for (const pair of pairs) {
      const stationTrees = [];
      if (pair.first != null) stationTrees.push({ point: pair.first, side: firstSide });
      if (pair.second != null) stationTrees.push({ point: pair.second, side: secondSide });
      if (station === 1) {
        stationTrees.sort((a, b) =>
          a.point.tree.id === anchor.id
            ? -1
            : b.point.tree.id === anchor.id
              ? 1
              : SIDE_ORDER[a.side] - SIDE_ORDER[b.side],
        );
      } else {
        stationTrees.sort((a, b) => SIDE_ORDER[a.side] - SIDE_ORDER[b.side]);
      }
      for (const entry of stationTrees) {
        route.push({
          tree_id: entry.point.tree.id,
          sequence_index: sequence++,
          corridor_index: corridor,
          station_index: station,
          side: entry.side,
        });
      }
      station++;
    }
    const last = pairs[pairs.length - 1];
    lastTree = last.first ?? last.second;
  }

  if (
    route[0].tree_id !== anchor.id ||
    new Set(route.map((item) => item.tree_id)).size !== sectionTrees.length
  ) {
    throw new InspectionRouteError('The generated route did not cover the section safely.');
  }
  return { startingTreeId: anchor.id, routeVersion: ROUTE_VERSION, route };
}

function treeCodeNumber(code) {
  const match = /(?:^|-)(\d+)$/.exec(code ?? '');
  return match == null ? null : Number.parseInt(match[1], 10);
}

function project(trees) {
  const latitudeOrigin = trees.reduce((sum, tree) => sum + Number(tree.latitude), 0) / trees.length;
  const longitudeOrigin =
    trees.reduce((sum, tree) => sum + Number(tree.longitude), 0) / trees.length;
  const longitudeScale = Math.cos((latitudeOrigin * Math.PI) / 180);
  return trees.map((tree) => ({
    tree,
    x: (Number(tree.longitude) - longitudeOrigin) * longitudeScale,
    y: Number(tree.latitude) - latitudeOrigin,
  }));
}

function dominantRowAxis(points) {
  let doubledX = 0;
  let doubledY = 0;
  for (const point of points) {
    let nearest = null;
    let nearestDistance = Infinity;
    for (const candidate of points) {
      if (point === candidate || candidate.tree.row_number !== point.tree.row_number) continue;
      const d = distance(point, candidate);
      if (d < nearestDistance) {
        nearest = candidate;
        nearestDistance = d;
      }
    }
    if (nearest == null || nearestDistance === 0) continue;
    const angle = Math.atan2(nearest.y - point.y, nearest.x - point.x);
    doubledX += Math.cos(2 * angle);
    doubledY += Math.sin(2 * angle);
  }
  if (doubledX === 0 && doubledY === 0) {
    throw new InspectionRouteError('Tree coordinates cannot establish a physical row direction.');
  }
  const angle = Math.atan2(doubledY, doubledX) / 2;
  return { x: Math.cos(angle), y: Math.sin(angle) };
}

function treeSpacing(points, axis) {
  const gaps = [];
  for (const rowPoints of groupBySourceRow(points).values()) {
    const ordered = sorted(rowPoints, axis);
    for (let index = 1; index < ordered.length; index++) {
      const gap = Math.abs(dot(ordered[index], axis) - dot(ordered[index - 1], axis));
      if (gap > 1e-12) gaps.push(gap);
    }
  }
  if (gaps.length === 0) {
    throw new InspectionRouteError('Tree spacing cannot establish physical row blocks.');
  }
  gaps.sort((a, b) => a - b);
  return gaps[Math.floor(gaps.length / 2)];
}

function splitPhysicalLanes(points, axis, gapThreshold) {
  const normal = { x: -axis.y, y: axis.x };
  const lanes = [];
  for (const rowPoints of groupBySourceRow(points).values()) {
    for (const block of splitAtProjectionGaps(rowPoints, normal, gapThreshold)) {
      for (const lane of splitAtProjectionGaps(block, axis, gapThreshold)) {
        lanes.push(makeLane(lane));
      }
    }
  }
  return lanes;
}

// Insertion order, like Dart's LinkedHashMap.
function groupBySourceRow(points) {
  const byRow = new Map();
  for (const point of points) {
    const key = point.tree.row_number;
    if (!byRow.has(key)) byRow.set(key, []);
    byRow.get(key).push(point);
  }
  return byRow;
}

function splitAtProjectionGaps(points, direction, gapThreshold) {
  const ordered = sorted(points, direction);
  const groups = [];
  let current = [ordered[0]];
  for (let index = 1; index < ordered.length; index++) {
    const previous = dot(ordered[index - 1], direction);
    const next = dot(ordered[index], direction);
    if (Math.abs(next - previous) > gapThreshold) {
      groups.push(current);
      current = [];
    }
    current.push(ordered[index]);
  }
  groups.push(current);
  return groups;
}

function walkingLaneOrder(lanes, anchorLane) {
  const remaining = lanes.filter((lane) => lane !== anchorLane);
  const ordered = [anchorLane];
  let reference = anchorLane.centroid;
  while (remaining.length > 0) {
    remaining.sort(
      (left, right) => distance(left.centroid, reference) - distance(right.centroid, reference),
    );
    const next = remaining.shift();
    ordered.push(next);
    if (ordered.length % 2 === 0) {
      const previous = ordered[ordered.length - 2].centroid;
      reference = {
        x: (previous.x + next.centroid.x) / 2,
        y: (previous.y + next.centroid.y) / 2,
      };
    } else {
      reference = next.centroid;
    }
  }
  return ordered;
}

function sorted(points, direction) {
  return [...points].sort((left, right) => dot(left, direction) - dot(right, direction));
}

function levelPairs(first, second, direction, tolerance) {
  const pairs = [];
  let i = 0;
  let j = 0;
  while (i < first.length || j < second.length) {
    if (i === first.length) {
      pairs.push({ first: null, second: second[j++] });
    } else if (j === second.length) {
      pairs.push({ first: first[i++], second: null });
    } else {
      const along = dot(first[i], direction);
      const opposite = dot(second[j], direction);
      if (Math.abs(along - opposite) <= tolerance) {
        pairs.push({ first: first[i++], second: second[j++] });
      } else if (along < opposite) {
        pairs.push({ first: first[i++], second: null });
      } else {
        pairs.push({ first: null, second: second[j++] });
      }
    }
  }
  return pairs;
}

function indexPairs(first, second) {
  const pairs = [];
  for (let index = 0; index < Math.max(first.length, second.length); index++) {
    pairs.push({
      first: index < first.length ? first[index] : null,
      second: index < second.length ? second[index] : null,
    });
  }
  return pairs;
}

function sideForLane(first, second, direction) {
  const midpoint = {
    x: (first.centroid.x + second.centroid.x) / 2,
    y: (first.centroid.y + second.centroid.y) / 2,
  };
  const offset = { x: first.centroid.x - midpoint.x, y: first.centroid.y - midpoint.y };
  const cross = direction.x * offset.y - direction.y * offset.x;
  return cross >= 0 ? 'left' : 'right';
}

function makeLane(points) {
  return {
    points,
    centroid: {
      x: points.reduce((sum, point) => sum + point.x, 0) / points.length,
      y: points.reduce((sum, point) => sum + point.y, 0) / points.length,
    },
  };
}

function dot(point, vector) {
  return point.x * vector.x + point.y * vector.y;
}

function negate(vector) {
  return { x: -vector.x, y: -vector.y };
}

function distance(a, b) {
  return Math.sqrt((a.x - b.x) ** 2 + (a.y - b.y) ** 2);
}
