# Obelisk Worlds (`/worlds`)

A zero-dependency playground for calm and emergent Opal interfaces, completely separate from Obelisk's Market Desk (`/`).

- Open **`/worlds`** in Obelisk (or click `Worlds ↗` in the bottom-right corner of the Desk).
- **`1`–`9`** jumps into a world; **`[` / `]`** cycles worlds from inside any view; **`← desk`** returns to Market Observation.
- **`0`** switches to live edge-1 Opal telemetry (when `OPAL_READ_TOKEN` or `OP_SERVICE_ACCOUNT_TOKEN` is present); **`1`–`4`** simulates Quiet, Unexplained Exit, Low Runway, and Ledger/Pool Drift.

## Adding a new World (60 seconds)

Drop a single file at `worlds/<name>/index.html`:

```html
<!doctype html>
<title>My World</title>
<meta name="opal:mood" content="emergent" />
<meta name="opal:tagline" content="What this mood shows" />
<script type="module">
  import { createOpal, mountDock } from '/worlds/shared/opal.js';
  import { extractField } from '/worlds/shared/field.js';

  const opal = createOpal();
  mountDock(opal, { currentId: 'my-world', hints: [['f', 'field']] });
  opal.subscribe((snap) => {
    const field = extractField(snap);
    // Pure deterministic projection of `field` -> Canvas / SVG / DOM
  });
</script>
```

`World.all` auto-discovers every `worlds/<name>/index.html` and `desktop/bin/build-rails` packages all git-tracked files under `worlds/` straight into `Obelisk.app`.
