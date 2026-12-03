// How Obelisk writes numbers. A price keeps its market's decimals; a change has a sign and a
// typographic minus (U+2212), as the Figma file draws it.

const MINUS = '−';

/** 97412.5 → "97,412.50". */
export function price(value: number, decimals = 2): string {
  const text = Math.abs(value).toLocaleString('en-US', { minimumFractionDigits: decimals, maximumFractionDigits: decimals });
  return value < 0 ? MINUS + text : text;
}

/** 0.4821 → "0.4821": a size in the base asset. */
export function size(value: number, decimals = 4): string {
  return price(value, decimals);
}

/** 2.41 → "+2.41%", −3.12 → "−3.12%". */
export function percent(value: number, decimals = 2): string {
  const text = Math.abs(value).toFixed(decimals) + '%';
  if (value > 0) return '+' + text;
  if (value < 0) return MINUS + text;
  return text;
}

/** Whether a change reads as up or down; zero reads as up. */
export function direction(value: number): 'up' | 'down' {
  return value < 0 ? 'down' : 'up';
}

/** 12.34 → "+12.3 bp", −4 → "−4.0 bp": an edge or a lean in basis points. */
export function bps(value: number, decimals = 1): string {
  const text = Math.abs(value).toFixed(decimals) + ' bp';
  if (value > 0) return '+' + text;
  if (value < 0) return MINUS + text;
  return text;
}

/** 25000 → "$25k", 5630 → "$5.6k", 950 → "$950": dollars, short. */
export function dollars(value: number): string {
  if (value < 1000) return '$' + value.toFixed(0);
  return '$' + (value / 1000).toFixed(1).replace(/\.0$/, '') + 'k';
}

/** 4 → "4s", 72 → "1m 12s", 3720 → "62m": how long something lasted. */
export function lasted(seconds: number): string {
  const whole = Math.round(seconds);
  if (whole < 60) return `${whole}s`;
  if (whole < 600) return `${Math.floor(whole / 60)}m ${whole % 60}s`;
  return `${Math.round(whole / 60)}m`;
}
