// Shared zero-dependency data, simulation, and navigation runtime for Obelisk Worlds.
// Works inside Obelisk Rails (/worlds/*) and offline in sample mode.

import { MINI_HOME_QUERY, MINI_GLANCE_QUERY, assertReadOnlyQuery } from './queries.js';

const GPUS = ['4×RTX 4090', '2×RTX 4090', '8×RTX 3090', '4×RTX 5090', '1×RTX 4090', '2×L40S'];
const SPARK_24H = [
  374, 381, 378, 386, 392, 395, 401, 398, 405, 410, 407, 412,
  415, 409, 414, 419, 422, 416, 418, 421, 417, 420, 419, 418.4,
];

function makeSimNodes() {
  return Array.from({ length: 400 }, (_, i) => {
    const provider = i < 284 ? 'Vast' : i < 366 ? 'Salad' : 'Clore';
    const gpu = GPUS[(i * 7 + 3) % GPUS.length];
    const earned = +(1.15 + ((i * 19) % 95) / 100).toFixed(2);
    const billed = +(0.34 + ((i * 11) % 38) / 100).toFixed(2);
    return {
      id: `${provider[0]}-${88000 + i}`,
      provider,
      gpu,
      earnedH: earned,
      billedH: billed,
      netH: +(earned - billed).toFixed(2),
      uptimeH: 4 + ((i * 13) % 72),
      status: 'earning',
      stage: 'profitable',
    };
  });
}

export function buildSimSnapshot(scenario = 'calm') {
  const nodes = makeSimNodes();
  let netH = 418.4;
  let burnH = 192.6;
  let poolPaidH = 434.2;
  let creditUsd = 12365;
  const exceptions = [];

  if (scenario === 'exit') {
    nodes[142].status = 'exit';
    nodes[142].stage = 'failed';
    nodes[143].status = 'warming';
    nodes[143].stage = 'rising';
    netH = 416.8;
    burnH = 191.8;
    poolPaidH = 432.1;
    exceptions.push({
      id: 'exc-exit',
      severity: 'bad',
      tag: 'Unexplained exit · 1 instance',
      time: '4m ago · edge-1',
      title: 'V-88142 (4×RTX 4090) exited with no cause recorded',
      fact: 'Last heartbeat 05:51:04 UTC · exit_code=null · ended_by_us=0 · Every exit must have a cause.',
      actions: [
        { id: 'case', label: 'Open OP case & capture logs', primary: true, resolveMsg: 'Opened OP-412 with container logs · back to quiet' },
        { id: 'inspect', label: 'Inspect machine', inspectProof: 'fleet', inspectNodeIdx: 142 },
      ],
    });
  } else if (scenario === 'runway') {
    creditUsd = 1040;
    exceptions.push({
      id: 'exc-runway',
      severity: 'warn',
      tag: 'Runway below 6h · Vast.ai',
      time: 'just now · opal.vast.account',
      title: '5.4 hours of Vast credit remaining ($1,040 at $192.60/hr burn)',
      fact: 'Source: min:opal.vast.account.hours_left{env:production} · 284 running instances depend on this balance.',
      actions: [
        { id: 'topup', label: 'Queue $5,000 Vast top-up', primary: true, danger: 'warn', resolveMsg: 'Top-up queued (+26h runway) · back to quiet' },
        { id: 'view-runway', label: 'View credit breakdown', inspectProof: 'runway' },
      ],
    });
  } else if (scenario === 'drift') {
    poolPaidH = 812.1;
    exceptions.push({
      id: 'exc-drift',
      severity: 'warn',
      tag: 'Reporting gap · Ledger vs Pool',
      time: '15m window · Datadog',
      title: 'HeroMiners cash paid ($812.10/hr) is 1.94× ledger net ($418.40/hr)',
      fact: 'Ledger sum:opal.vast.ledger.earned_usd_h vs pool paid_total_coin × price_usd. Treat as reporting bug.',
      actions: [
        { id: 'file-drift', label: 'File gauge bug case', primary: true, resolveMsg: 'Filed gauge discrepancy case · back to quiet' },
        { id: 'open-money', label: 'Compare both numbers', inspectProof: 'money' },
      ],
    });
  }

  const earning = nodes.filter((n) => n.status === 'earning').length;
  const unexplained = nodes.filter((n) => n.status === 'exit').length;
  const hoursLeft = +(creditUsd / burnH).toFixed(1);
  const status = exceptions.some((e) => e.severity === 'bad')
    ? 'bad'
    : exceptions.some((e) => e.severity === 'warn')
      ? 'warn'
      : 'calm';

  const now = new Date();
  const history = SPARK_24H.map((v, i) => ({
    at: new Date(now.getTime() - (SPARK_24H.length - 1 - i) * 3600_000).toISOString(),
    netH: v,
    revenueH: +(v + burnH).toFixed(2),
    rentH: burnH,
    running: earning,
  }));

  const recentExits = [
    ...(unexplained ? [{ time: '05:51 UTC', id: 'V-88142', provider: 'Vast', cause: 'unknown — reporting bug', unexplained: true }] : []),
    { time: '03:14 UTC', id: 'V-87912', provider: 'Vast', cause: 'Host preempted (spot outbid)', unexplained: false },
    { time: '01:02 UTC', id: 'S-87804', provider: 'Salad', cause: 'Node rebooted by host', unexplained: false },
    { time: '22:41 UTC', id: 'C-87640', provider: 'Clore', cause: 'Lease expired naturally', unexplained: false },
  ];

  return {
    source: `sim:${scenario}`,
    scenario,
    host: 'sample',
    readAt: now.toISOString(),
    status,
    headline: status === 'calm' ? 'All quiet.' : status === 'warn' ? `${exceptions.length} thing to glance at.` : `${exceptions.length} thing needs you.`,
    money: {
      netH,
      earnedH: +(netH + burnH).toFixed(2),
      billedH: burnH,
      poolPaidH,
      dailyUsd: Math.round(netH * 24),
      prices: [{ coin: 'PRL', spotUsd: 0.00412 }, { coin: 'XMR', spotUsd: 184.2 }],
      history,
    },
    fleet: {
      target: 400,
      earning,
      running: nodes.filter((n) => n.status !== 'exit').length,
      total: nodes.length,
      providers: [
        { name: 'Vast', count: 284, spendH: 136.4, creditUsd: Math.round(creditUsd * 0.71) },
        { name: 'Salad', count: 82, spendH: 38.1, creditUsd: Math.round(creditUsd * 0.20) },
        { name: 'Clore', count: 34, spendH: 18.1, creditUsd: Math.round(creditUsd * 0.09) },
      ],
      nodes,
    },
    runway: { hoursLeft, creditUsd, burnH },
    exits: { endedByUs: 0, unexplained, recent: recentExits },
    exceptions,
    auditLog: [
      { time: '05:54', msg: 'Verified 400/400 heartbeats · 0 unexplained exits' },
      { time: '05:31', msg: 'Held Vast #88219 through transient 9s reconnect' },
      { time: '04:48', msg: 'Synced HeroMiners payout batch (+4,180 PRL)' },
      { time: '03:14', msg: 'Logged host preemption on V-87912 (cause recorded)' },
    ],
    spotOffers: [
      { id: 'offer-991', provider: 'Vast', gpu: '4×RTX 4090', rentH: 0.72, estNetH: 1.38, margin: '+92%' },
      { id: 'offer-992', provider: 'Vast', gpu: '4×RTX 5090', rentH: 1.18, estNetH: 2.04, margin: '+73%' },
      { id: 'offer-993', provider: 'Clore', gpu: '2×RTX 4090', rentH: 0.39, estNetH: 0.67, margin: '+71%' },
    ],
  };
}

export function normalizeLiveSnapshot(home, glance, host = 'edge-1') {
  const money = home?.dashboard?.money ?? {};
  const instances = home?.dashboard?.instances ?? [];
  const history = home?.dashboard?.history ?? [];
  const prices = home?.dashboard?.prices ?? [];
  const account = glance?.dashboard?.account ?? {};
  const rawGlance = glance?.vastGlance ?? [];
  const rawEvents = home?.vastEvents ?? [];

  const earnedH = Number(money.revenueH ?? money.rentedH ?? 0);
  const billedH = Number(money.spendH ?? money.vastBilledH ?? 0);
  const netH = Number(money.profitH ?? (earnedH - billedH));

  const nodes = rawGlance.map((g) => ({
    id: String(g.id),
    provider: 'Vast',
    gpu: g.card || 'GPU',
    earnedH: g.netH != null ? +(Number(g.netH) + 0.4).toFixed(2) : 0,
    billedH: 0.4,
    netH: Number(g.netH ?? 0),
    uptimeH: Math.max(0, Math.round(Number(g.ageS ?? 0) / 3600)),
    status: g.stage === 'failed' ? 'exit' : (g.stage === 'gold' || g.stage === 'profitable') ? 'earning' : 'warming',
    stage: g.stage ?? 'waiting',
  }));

  const runningByProvider = new Map();
  for (const row of instances) {
    if (row.state !== 'running') continue;
    const key = row.provider[0].toUpperCase() + row.provider.slice(1);
    const prev = runningByProvider.get(key) ?? { name: key, count: 0, spendH: 0 };
    prev.count += Number(row.count ?? 0);
    prev.spendH = +(prev.spendH + Number(row.spendH ?? 0)).toFixed(2);
    runningByProvider.set(key, prev);
  }
  const providers = [...runningByProvider.values()];
  const runningTotal = providers.reduce((s, p) => s + p.count, 0) || nodes.filter((n) => n.status !== 'exit').length;
  const earning = nodes.length ? nodes.filter((n) => n.status === 'earning').length : runningTotal;

  const creditUsd = account.creditUsd != null ? Number(account.creditUsd) : null;
  const burnH = Number(account.billedH ?? billedH ?? 0);
  const hoursLeft = account.hoursLeft != null
    ? Number(account.hoursLeft)
    : (creditUsd != null && burnH > 0 ? +(creditUsd / burnH).toFixed(1) : null);

  const recentExits = rawEvents
    .filter((ev) => /exit|stop|fail|preempt|lost|destroy/i.test(`${ev.kind} ${ev.detail}`))
    .slice(0, 12)
    .map((ev) => {
      const unexplained = !ev.detail || /unknown|no cause|unexplained/i.test(ev.detail);
      return {
        time: ev.occurredAt ? `${new Date(ev.occurredAt).toISOString().slice(11, 16)} UTC` : '—',
        id: ev.instanceId ? String(ev.instanceId) : '—',
        provider: 'Vast',
        cause: ev.detail || ev.kind || 'unknown',
        unexplained,
      };
    });

  const unexplained = recentExits.filter((e) => e.unexplained).length;
  const failedNodes = nodes.filter((n) => n.status === 'exit');

  const exceptions = [];
  if (unexplained > 0) {
    const first = recentExits.find((e) => e.unexplained);
    exceptions.push({
      id: 'live-unexplained-exit',
      severity: 'bad',
      tag: `Unexplained exit · ${unexplained}`,
      time: first.time,
      title: `${first.id} exited without a recorded cause`,
      fact: `Event detail: "${first.cause}". Source: /worlds/graphql vastEvents.`,
      actions: [
        { id: 'ack', label: 'Acknowledge locally', primary: true, resolveMsg: 'Acknowledged in this view' },
        { id: 'open-exits', label: 'Inspect exits', inspectProof: 'exits' },
      ],
    });
  }
  if (failedNodes.length > 0) {
    exceptions.push({
      id: 'live-failed-nodes',
      severity: 'bad',
      tag: `Failed stage · ${failedNodes.length}`,
      time: 'live · vastGlance',
      title: `${failedNodes.length} instance(s) in failed stage (${failedNodes[0].id})`,
      fact: `Hardware: ${failedNodes[0].gpu}. Source: /worlds/graphql vastGlance.`,
      actions: [
        { id: 'ack', label: 'Acknowledge locally', primary: true, resolveMsg: 'Acknowledged in this view' },
        { id: 'open-fleet', label: 'Inspect fleet', inspectProof: 'fleet', inspectNodeIdx: nodes.indexOf(failedNodes[0]) },
      ],
    });
  }
  if (hoursLeft != null && hoursLeft < 6) {
    exceptions.push({
      id: 'live-runway',
      severity: 'warn',
      tag: 'Runway below 6h',
      time: 'live · account',
      title: `${hoursLeft.toFixed(1)} hours left ($${Math.round(creditUsd ?? 0).toLocaleString()} at $${burnH.toFixed(2)}/hr)`,
      fact: 'Source: /worlds/graphql dashboard.account.',
      actions: [
        { id: 'ack', label: 'Acknowledge locally', primary: true, resolveMsg: 'Acknowledged in this view' },
        { id: 'open-runway', label: 'Inspect runway', inspectProof: 'runway' },
      ],
    });
  }

  const status = exceptions.some((e) => e.severity === 'bad')
    ? 'bad'
    : exceptions.some((e) => e.severity === 'warn')
      ? 'warn'
      : 'calm';

  return {
    source: 'live',
    scenario: 'live',
    host,
    readAt: home?.readAt ?? new Date().toISOString(),
    status,
    headline: status === 'calm' ? 'All quiet.' : status === 'warn' ? `${exceptions.length} thing to glance at.` : `${exceptions.length} thing needs you.`,
    money: {
      netH: +netH.toFixed(2),
      earnedH: +earnedH.toFixed(2),
      billedH: +billedH.toFixed(2),
      poolPaidH: null,
      dailyUsd: Math.round(netH * 24),
      prices: prices.map((p) => ({ coin: p.coin, spotUsd: p.spotUsd })),
      history: history.map((pt) => ({
        at: pt.at,
        netH: Number(pt.netH ?? 0),
        revenueH: Number(pt.revenueH ?? 0),
        rentH: Number(pt.rentH ?? 0),
        running: Number(pt.running ?? 0),
      })),
    },
    fleet: {
      target: 400,
      earning,
      running: runningTotal,
      total: Math.max(nodes.length, runningTotal),
      providers,
      nodes,
    },
    runway: { hoursLeft, creditUsd, burnH: +burnH.toFixed(2) },
    exits: { endedByUs: 0, unexplained, recent: recentExits },
    exceptions,
    auditLog: rawEvents.slice(0, 6).map((ev) => ({
      time: ev.occurredAt ? new Date(ev.occurredAt).toISOString().slice(11, 16) : '—',
      msg: `${ev.kind}${ev.instanceId ? ` #${ev.instanceId}` : ''}${ev.detail ? ` — ${ev.detail}` : ''}`,
    })),
    spotOffers: [],
  };
}

async function queryGraphql(query, variables = {}) {
  assertReadOnlyQuery(query);
  const res = await fetch('/worlds/graphql', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ query, variables }),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const payload = await res.json();
  if (payload.errors?.length) throw new Error(payload.errors.map((e) => e.message).join('; '));
  return payload.data;
}

export function createOpal({ pollMs = 15_000 } = {}) {
  const params = new URLSearchParams(window.location.search);
  const listeners = new Set();
  const dismissedIds = new Set();

  let mode = params.get('mode') || 'auto';
  let snapshot = buildSimSnapshot(mode === 'auto' || mode === 'live' ? 'calm' : mode);
  let liveAvailable = false;
  let liveError = null;
  let secondsAgo = 0;
  let worlds = [];
  let liveHost = 'edge-1';

  function emit() {
    const view = {
      ...snapshot,
      secondsAgo,
      liveAvailable,
      liveError,
      mode: snapshot.source === 'live' ? 'live' : snapshot.scenario,
      worlds,
    };
    for (const fn of listeners) fn(view, api);
  }

  async function refresh() {
    if (mode !== 'live' && mode !== 'auto') { secondsAgo = 0; emit(); return; }
    try {
      const [home, glance] = await Promise.all([
        queryGraphql(MINI_HOME_QUERY),
        queryGraphql(MINI_GLANCE_QUERY).catch(() => null),
      ]);
      const next = normalizeLiveSnapshot(home, glance, liveHost);
      next.exceptions = next.exceptions.filter((e) => !dismissedIds.has(e.id));
      next.status = next.exceptions.some((e) => e.severity === 'bad')
        ? 'bad'
        : next.exceptions.some((e) => e.severity === 'warn')
          ? 'warn'
          : 'calm';
      next.headline = next.status === 'calm' ? 'All quiet.' : next.status === 'warn' ? `${next.exceptions.length} thing to glance at.` : `${next.exceptions.length} thing needs you.`;
      snapshot = next;
      liveAvailable = true;
      liveError = null;
      secondsAgo = 0;
      mode = 'live';
      emit();
    } catch (err) {
      liveError = err.message;
      if (mode === 'auto') { mode = 'calm'; snapshot = buildSimSnapshot('calm'); }
      emit();
    }
  }

  async function boot() {
    try {
      const [cfgRes, listRes] = await Promise.all([
        fetch('/worlds/config.json').then((r) => (r.ok ? r.json() : null)).catch(() => null),
        fetch('/worlds/list.json').then((r) => (r.ok ? r.json() : [])).catch(() => []),
      ]);
      if (Array.isArray(listRes)) worlds = listRes;
      if (cfgRes) {
        liveAvailable = Boolean(cfgRes.live);
        liveHost = cfgRes.host || 'edge-1';
        if (mode === 'auto') mode = cfgRes.live ? 'live' : 'calm';
      }
    } catch {
      if (mode === 'auto') mode = 'calm';
    }
    if (mode === 'live') await refresh();
    else { snapshot = buildSimSnapshot(mode === 'auto' ? 'calm' : mode); emit(); }
  }

  const pollTimer = setInterval(() => { if (mode === 'live') void refresh(); }, pollMs);
  const secTimer = setInterval(() => {
    secondsAgo += 1;
    if (mode !== 'live' && secondsAgo % 12 === 0) {
      const jitter = (Math.random() - 0.5) * 0.5;
      snapshot.money.netH = +(snapshot.money.netH + jitter).toFixed(2);
      snapshot.money.dailyUsd = Math.round(snapshot.money.netH * 24);
    }
    emit();
  }, 1000);

  const api = {
    subscribe(fn) {
      listeners.add(fn);
      fn({ ...snapshot, secondsAgo, liveAvailable, liveError, mode: snapshot.source === 'live' ? 'live' : snapshot.scenario, worlds }, api);
      return () => listeners.delete(fn);
    },
    setMode(nextMode) {
      mode = nextMode;
      dismissedIds.clear();
      const url = new URL(window.location.href);
      url.searchParams.set('mode', nextMode);
      window.history.replaceState({}, '', url);
      if (nextMode === 'live') void refresh();
      else { snapshot = buildSimSnapshot(nextMode); secondsAgo = 0; emit(); }
    },
    resolveException(excId, actId) {
      const exc = snapshot.exceptions.find((e) => e.id === excId);
      const act = exc?.actions.find((a) => a.id === actId);
      if (!exc || !act) return null;
      dismissedIds.add(excId);
      if (excId === 'exc-exit') {
        if (snapshot.fleet.nodes[142]) snapshot.fleet.nodes[142].status = 'earning';
        if (snapshot.fleet.nodes[143]) snapshot.fleet.nodes[143].status = 'earning';
        snapshot.fleet.earning = snapshot.fleet.nodes.filter((n) => n.status === 'earning').length;
        snapshot.exits.unexplained = 0;
        snapshot.exits.recent = snapshot.exits.recent.filter((r) => !r.unexplained);
      } else if (excId === 'exc-runway') {
        snapshot.runway.creditUsd = 6040;
        snapshot.runway.hoursLeft = +(6040 / snapshot.runway.burnH).toFixed(1);
      } else if (excId === 'exc-drift') {
        snapshot.money.poolPaidH = 434.2;
      }
      snapshot.exceptions = snapshot.exceptions.filter((e) => e.id !== excId);
      snapshot.status = snapshot.exceptions.some((e) => e.severity === 'bad')
        ? 'bad'
        : snapshot.exceptions.some((e) => e.severity === 'warn')
          ? 'warn'
          : 'calm';
      snapshot.headline = snapshot.status === 'calm' ? 'All quiet.' : snapshot.status === 'warn' ? `${snapshot.exceptions.length} thing to glance at.` : `${snapshot.exceptions.length} thing needs you.`;
      snapshot.auditLog.unshift({ time: new Date().toISOString().slice(11, 16), msg: `Resolved: ${(act.resolveMsg || act.label).split(' · ')[0]}` });
      emit();
      return act.resolveMsg || 'Resolved · back to quiet';
    },
    healNode(idx) {
      const node = snapshot.fleet.nodes[idx];
      if (!node) return;
      node.status = 'earning';
      snapshot.fleet.earning = snapshot.fleet.nodes.filter((n) => n.status === 'earning').length;
      snapshot.exits.unexplained = snapshot.fleet.nodes.filter((n) => n.status === 'exit').length;
      snapshot.exceptions = snapshot.exceptions.filter((e) => e.id !== 'exc-exit');
      if (!snapshot.exceptions.length) { snapshot.status = 'calm'; snapshot.headline = 'All quiet.'; }
      emit();
    },
    rentOffer(offerId) {
      const offer = snapshot.spotOffers?.find((o) => o.id === offerId);
      if (!offer) return null;
      snapshot.money.netH = +(snapshot.money.netH + offer.estNetH).toFixed(2);
      snapshot.money.dailyUsd = Math.round(snapshot.money.netH * 24);
      emit();
      return offer;
    },
    cycleWorld(currentId, delta = 1) {
      if (!worlds.length) return;
      const idx = worlds.findIndex((w) => w.id === currentId);
      const next = worlds[(idx + delta + worlds.length) % worlds.length];
      if (!next) return;
      const q = mode && mode !== 'auto' ? `?mode=${encodeURIComponent(mode)}` : '';
      window.location.href = `${next.href}${q}`;
    },
    refresh,
    destroy() { clearInterval(pollTimer); clearInterval(secTimer); },
  };

  void boot();
  return api;
}

export function mountDock(opal, { currentId, hints = [] } = {}) {
  try { localStorage.setItem('obelisk:lastWorld', currentId); } catch {}

  const style = document.createElement('style');
  style.textContent = `
    .ob-world-dock {
      position: fixed; bottom: 0; left: 0; right: 0;
      padding: 10px 18px;
      display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px;
      font-family: ui-monospace, "SF Mono", "JetBrains Mono", Menlo, monospace;
      font-size: 10.5px; color: var(--dock-dim, #6b7280);
      pointer-events: none; z-index: 50;
    }
    .ob-world-dock > * { pointer-events: auto; }
    .ob-world-dock-left, .ob-world-dock-right { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
    .ob-world-dock-hints { display: flex; gap: 10px; opacity: 0.72; }
    .ob-world-dock-switch, .ob-world-dock-sim {
      display: flex; align-items: center; gap: 3px; opacity: 0.45; transition: opacity 160ms ease;
    }
    .ob-world-dock-switch:hover, .ob-world-dock-switch:focus-within,
    .ob-world-dock-sim:hover, .ob-world-dock-sim:focus-within { opacity: 1; }
    .ob-world-dock a, .ob-world-dock button {
      font: inherit; color: inherit; text-decoration: none; background: none;
      border: 1px solid transparent; border-radius: 3px; padding: 2px 6px; cursor: pointer;
    }
    .ob-world-dock a:hover, .ob-world-dock button:hover {
      color: var(--dock-ink, currentColor); border-color: var(--dock-line, rgba(128,128,128,0.35));
    }
    .ob-world-dock [aria-current="page"], .ob-world-dock [aria-pressed="true"] {
      color: var(--dock-ink, currentColor);
      border-color: var(--dock-line-strong, rgba(128,128,128,0.55));
      font-weight: 600;
    }
    .ob-world-dock kbd { font: inherit; padding: 0 3px; border: 1px solid rgba(128,128,128,0.35); border-radius: 2px; }
  `;
  document.head.appendChild(style);

  const footer = document.createElement('footer');
  footer.className = 'ob-world-dock';
  document.body.appendChild(footer);

  function renderDock(snap) {
    const modeQuery = snap.mode ? `?mode=${encodeURIComponent(snap.mode)}` : '';
    const worldsHtml = (snap.worlds || []).map((w) =>
      `<a href="${w.href}${modeQuery}" ${w.id === currentId ? 'aria-current="page"' : ''}>${w.id}</a>`
    ).join('');
    const hintsHtml = hints.map(([k, label]) => `<span><kbd>${k}</kbd> ${label}</span>`).join('');

    footer.innerHTML = `
      <div class="ob-world-dock-left">
        <div class="ob-world-dock-hints">${hintsHtml}<span><kbd>[</kbd><kbd>]</kbd> world</span></div>
        <nav class="ob-world-dock-switch" aria-label="Worlds">
          <a href="/" title="Back to Market Desk">← desk</a>
          <a href="/worlds" title="All worlds">all</a>
          ${worldsHtml}
        </nav>
      </div>
      <div class="ob-world-dock-right">
        <div class="ob-world-dock-sim" role="group" aria-label="Signal mode">
          ${snap.liveAvailable ? `<button data-opal-mode="live" aria-pressed="${snap.mode === 'live'}">0 live</button>` : ''}
          <button data-opal-mode="calm" aria-pressed="${snap.mode === 'calm'}">1 quiet</button>
          <button data-opal-mode="exit" aria-pressed="${snap.mode === 'exit'}">2 exit</button>
          <button data-opal-mode="runway" aria-pressed="${snap.mode === 'runway'}">3 runway</button>
          <button data-opal-mode="drift" aria-pressed="${snap.mode === 'drift'}">4 drift</button>
        </div>
      </div>
    `;
  }

  footer.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-opal-mode]');
    if (btn) opal.setMode(btn.dataset.opalMode);
  });

  document.addEventListener('keydown', (e) => {
    if (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA' || e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.key === '[') { e.preventDefault(); opal.cycleWorld(currentId, -1); }
    else if (e.key === ']') { e.preventDefault(); opal.cycleWorld(currentId, 1); }
    else if (e.key === '0') opal.setMode('live');
    else if (e.key === '1') opal.setMode('calm');
    else if (e.key === '2') opal.setMode('exit');
    else if (e.key === '3') opal.setMode('runway');
    else if (e.key === '4') opal.setMode('drift');
  });

  return opal.subscribe(renderDock);
}
