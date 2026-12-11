// Deterministic Field-First Signal Projection Engine (inspired by satoramoto-labs/ten-billion-lives).
//
// Core contract:
//   compact signal vector -> conserved integer field + deterministic hash
//                         -> pure seeded manifestation queries (buildings, flights, trains)
//                         -> disposable Canvas/SVG projection
//
// Zero Math.random(). Camera and renderer state never flow back into authority.
// Two observers given the same signal snapshot and clock `t` produce identical identities,
// coordinates, itineraries, and semantic hashes.

export function hash32(seed, ...parts) {
  let h = (2166136261 ^ (seed >>> 0)) >>> 0;
  for (const part of parts) {
    const str = String(part);
    for (let i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619) >>> 0;
    }
    h ^= 0xff;
    h = Math.imul(h, 16777619) >>> 0;
  }
  // Murmur3 finalizer avalanche
  h ^= h >>> 16;
  h = Math.imul(h, 0x85ebca6b) >>> 0;
  h ^= h >>> 13;
  h = Math.imul(h, 0xc2b2ae35) >>> 0;
  h ^= h >>> 16;
  return h >>> 0;
}

export function unit(seed, ...parts) {
  return hash32(seed, ...parts) / 4294967296;
}

export function pick(seed, key, list) {
  if (!list.length) return undefined;
  return list[hash32(seed, key) % list.length];
}

// Authoritative compact signal vector extracted from any Opal snapshot.
// Every emergent visualization projects purely from these 8 conserved signals.
export function extractField(snap) {
  const earning = Math.max(0, Math.round(snap.fleet.earning));
  const target = Math.max(1, Math.round(snap.fleet.target || 400));
  const warming = snap.fleet.nodes.filter((n) => n.status === 'warming').length;
  const exited = snap.fleet.nodes.filter((n) => n.status === 'exit').length;
  const idle = Math.max(0, target - earning - warming - exited);

  const netH = Number(snap.money.netH || 0);
  const earnedH = Number(snap.money.earnedH || 0);
  const billedH = Number(snap.money.billedH || 0);
  const poolPaidH = snap.money.poolPaidH != null ? Number(snap.money.poolPaidH) : null;
  const runwayH = snap.runway.hoursLeft != null ? Number(snap.runway.hoursLeft) : 48;

  // Normalized continuous pressures [0, 1+]
  const prosperity = Math.max(0, Math.min(1.5, netH / 420));
  const occupancy = Math.max(0, Math.min(1, earning / target));
  const reserve = Math.max(0, Math.min(1, runwayH / 48));
  const driftRatio = poolPaidH != null && netH > 0 ? +(poolPaidH / netH).toFixed(2) : 1.0;

  const provTotal = Math.max(1, snap.fleet.providers.reduce((s, p) => s + p.count, 0));
  const shares = snap.fleet.providers.length
    ? snap.fleet.providers.map((p) => ({ name: p.name, count: p.count, share: p.count / provTotal, spendH: p.spendH }))
    : [
        { name: 'Vast', count: Math.round(earning * 0.71), share: 0.71, spendH: billedH * 0.71 },
        { name: 'Salad', count: Math.round(earning * 0.20), share: 0.20, spendH: billedH * 0.20 },
        { name: 'Clore', count: Math.max(0, earning - Math.round(earning * 0.91)), share: 0.09, spendH: billedH * 0.09 },
      ];

  const faultKinds = snap.exceptions.map((e) => e.id).sort();
  const seed = hash32(
    0x0ba1_2026,
    earning,
    warming,
    exited,
    Math.round(netH),
    Math.round(runwayH * 10),
    Math.round(driftRatio * 100),
    faultKinds.join(','),
  );

  return {
    seed,
    hash: seed.toString(16).padStart(8, '0'),
    status: snap.status,
    conserved: { target, earning, warming, exited, idle },
    signals: {
      netH,
      earnedH,
      billedH,
      poolPaidH,
      runwayH,
      prosperity,
      occupancy,
      reserve,
      driftRatio,
      unexplainedExits: snap.exits.unexplained,
    },
    shares,
    faults: snap.exceptions,
    nodes: snap.fleet.nodes,
  };
}

// 1. SIMCITY MANIFESTATION: Pure seeded projection of 64 city parcels (each parcel represents ~6.25 GPU instances).
const TOWER_NAMES = [
  'Helios', 'Keryx', 'Brindle', 'Basalt', 'Quartz', 'Meridian', 'Lantern', 'Foundry',
  'Solstice', 'Harbor', 'Vesper', 'Aurelia', 'Sable', 'Citadel', 'Atrium', 'Vanguard',
];

export function manifestCity(field) {
  const parcels = [];
  const grid = 8; // 8x8 = 64 blocks covering all 400 instances cleanly
  const totalSlots = grid * grid;
  const vastCutoff = Math.round(totalSlots * (field.shares[0]?.share ?? 0.71));
  const saladCutoff = vastCutoff + Math.round(totalSlots * (field.shares[1]?.share ?? 0.20));

  for (let i = 0; i < totalSlots; i++) {
    const gx = i % grid;
    const gy = Math.floor(i / grid);
    const district = i < vastCutoff ? 'Vast' : i < saladCutoff ? 'Salad' : 'Clore';
    const nodeStart = Math.floor((i * field.nodes.length) / totalSlots);
    const nodeEnd = Math.max(nodeStart + 1, Math.floor(((i + 1) * field.nodes.length) / totalSlots));
    const slice = field.nodes.slice(nodeStart, nodeEnd);

    const hasExit = slice.some((n) => n.status === 'exit');
    const hasWarm = slice.some((n) => n.status === 'warming');
    const sliceNet = slice.reduce((s, n) => s + n.netH, 0);

    // Deterministic height driven by prosperity + seeded urban zoning (taller near center)
    const distFromCenter = Math.hypot(gx - 3.5, gy - 3.5) / 5;
    const baseZ = 0.28 + (1 - distFromCenter) * 0.55 + unit(0x51a7, 'h', i) * 0.35;
    const stories = hasExit
      ? 2
      : Math.max(2, Math.min(14, Math.round(baseZ * 10 * (0.65 + field.signals.prosperity * 0.45))));

    const litRatio = hasExit
      ? 0.08
      : hasWarm
        ? 0.45
        : Math.min(0.96, 0.45 + field.signals.occupancy * 0.35 + field.signals.reserve * 0.16);

    const name = `${pick(0x51a7, `n:${i}`, TOWER_NAMES)} ${String.fromCharCode(65 + gx)}${gy + 1}`;
    parcels.push({
      index: i,
      gx,
      gy,
      name,
      district,
      stories,
      litRatio,
      state: hasExit ? 'outage' : hasWarm ? 'warming' : field.signals.reserve < 0.2 ? 'brownout' : 'powered',
      nodeCount: slice.length,
      netH: +sliceNet.toFixed(2),
      sampleNode: slice[0] || null,
      windowSeed: hash32(0x51a7, 'win', i),
    });
  }

  // Deterministic transit cars flowing along avenues as a function of continuous time `t`
  const carCount = Math.round(18 + field.signals.prosperity * 22);
  return { grid, parcels, carCount };
}

// 2. AIRPORT MANIFESTATION: Deterministic flights, gates, runways, and continuous analytical trajectories.
const AIRLINE_PREFIX = { Vast: 'VST', Salad: 'SLD', Clore: 'CLR' };
const ORIGINS = ['SFO', 'NRT', 'FRA', 'LHR', 'SIN', 'ZRH', 'AMS', 'YUL', 'ICN', 'SYD'];

export function manifestAirport(field, timeSec) {
  const runwayClosed = field.faults.some((f) => f.severity === 'bad');
  const fuelLow = field.signals.reserve < 0.2;
  const drift = field.signals.driftRatio > 1.5;

  const gateCount = 16;
  const gates = Array.from({ length: gateCount }, (_, i) => {
    const provider = i < 11 ? 'Vast' : i < 14 ? 'Salad' : 'Clore';
    const nodeStart = Math.floor((i * field.nodes.length) / gateCount);
    const slice = field.nodes.slice(nodeStart, nodeStart + 25);
    const hasExit = slice.some((n) => n.status === 'exit');
    const hasWarm = slice.some((n) => n.status === 'warming');
    return {
      id: `${provider[0]}${i + 1}`,
      index: i,
      provider,
      callsign: `${AIRLINE_PREFIX[provider]}-${400 + i}`,
      origin: pick(0xa170, `orig:${i}`, ORIGINS),
      instances: slice.length,
      netH: +slice.reduce((s, n) => s + n.netH, 0).toFixed(2),
      status: hasExit ? 'fault' : hasWarm ? 'boarding' : 'active',
      sampleNode: slice[0] || null,
    };
  });

  // 14 continuous deterministic aircraft trajectories (no stored state — pure f(i, t, field))
  const speed = 0.045 + field.signals.prosperity * 0.03;
  const flightCount = 14;
  const flights = Array.from({ length: flightCount }, (_, i) => {
    const provider = i < 10 ? 'Vast' : i < 12 ? 'Salad' : 'Clore';
    const phase = (unit(0xa170, 'ph', i) + timeSec * speed * (0.8 + unit(0xa170, 'sp', i) * 0.4)) % 1;
    const isFaultAircraft = runwayClosed && i === 2;
    const callsign = `${AIRLINE_PREFIX[provider]}-${104 + i * 17}`;
    const kind = i % 2 === 0 ? 'ARR' : 'DEP';
    const route = pick(0xa170, `rt:${i}`, ORIGINS);
    const altitude = isFaultAircraft
      ? 4200
      : kind === 'ARR'
        ? Math.max(0, Math.round((1 - phase) * 9000))
        : Math.round(phase * 12000);
    return {
      id: callsign,
      provider,
      kind,
      route,
      phase,
      holding: isFaultAircraft || (fuelLow && i % 5 === 0),
      altitude,
      yieldH: +(18 + unit(0xa170, 'y', i) * 28 * field.signals.prosperity).toFixed(2),
    };
  });

  return {
    runways: [
      { id: '28L', status: runwayClosed ? 'closed' : fuelLow ? 'caution' : 'clear', role: 'Arrivals · Vast/Salad' },
      { id: '28R', status: drift ? 'caution' : 'clear', role: 'Departures · Payouts' },
    ],
    gates,
    flights,
  };
}

// 3. SUBWAY / TRAINS MANIFESTATION: Deterministic metro lines, stations, signal blocks, and moving consists.
export function manifestSubway(field, timeSec) {
  const hasBad = field.faults.some((f) => f.severity === 'bad');
  const hasWarn = field.faults.some((f) => f.severity === 'warn');

  const lines = [
    {
      id: 'vast',
      name: 'Vast Express',
      code: 'V1',
      color: '#34d399',
      share: field.shares[0]?.count ?? 284,
      spendH: field.shares[0]?.spendH ?? 136.4,
      signal: hasBad ? 'red' : hasWarn ? 'amber' : 'green',
      stations: ['Market', 'Bid Yard', 'Vast 284', 'Relay', 'HeroMiners', 'Treasury'],
    },
    {
      id: 'salad',
      name: 'Salad Crosstown',
      code: 'S2',
      color: '#38bdf8',
      share: field.shares[1]?.count ?? 82,
      spendH: field.shares[1]?.spendH ?? 38.1,
      signal: field.signals.reserve < 0.2 ? 'amber' : 'green',
      stations: ['Registry', 'Groups', 'Salad 82', 'Relay', 'HeroMiners', 'Treasury'],
    },
    {
      id: 'clore',
      name: 'Clore Spur',
      code: 'C3',
      color: '#a78bfa',
      share: field.shares[2]?.count ?? 34,
      spendH: field.shares[2]?.spendH ?? 18.1,
      signal: field.signals.driftRatio > 1.5 ? 'amber' : 'green',
      stations: ['Spot Desk', 'Orders', 'Clore 34', 'Relay', 'HeroMiners', 'Treasury'],
    },
  ];

  // Deterministic consists per line: pure f(line, idx, t, field)
  const baseSpeed = 0.055 + field.signals.prosperity * 0.04;
  const trains = [];
  for (const line of lines) {
    const count = line.id === 'vast' ? 5 : line.id === 'salad' ? 3 : 2;
    for (let i = 0; i < count; i++) {
      const held = line.signal === 'red' && i === 1;
      const offset = i / count + unit(0x74a1, line.id, i) * 0.06;
      const pos = held ? 0.44 : (offset + timeSec * baseSpeed * (line.signal === 'amber' ? 0.55 : 1)) % 1;
      const stationIdx = Math.min(line.stations.length - 1, Math.floor(pos * line.stations.length));
      trains.push({
        id: `${line.code}-${10 + i}`,
        lineId: line.id,
        lineName: line.name,
        color: line.color,
        cars: Math.max(3, Math.min(8, Math.round(line.share / (count * 9)))),
        pos,
        held,
        signal: held ? 'red' : line.signal,
        nextStation: line.stations[(stationIdx + 1) % line.stations.length],
        cargoUsdH: +((field.signals.netH * (line.share / 400)) / count).toFixed(2),
      });
    }
  }

  return { lines, trains };
}
