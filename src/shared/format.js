// Number / time formatting, ported from Format.lua.

/** 1234567 -> "1,234,567" */
export function commas(n) {
  n = Math.floor(n || 0);
  return (n < 0 ? '-' : '') + Math.abs(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}

/** 1234567 -> "1.23M" */
export function short(n) {
  n = Math.floor(n || 0);
  const a = Math.abs(n);
  const sign = n < 0 ? '-' : '';
  const trim = (s) => s.replace(/\.?0+$/, '');
  if (a >= 1e9) return sign + trim((a / 1e9).toFixed(2)) + 'B';
  if (a >= 1e6) return sign + trim((a / 1e6).toFixed(2)) + 'M';
  if (a >= 1e4) return sign + (a / 1e3).toFixed(1).replace(/\.0$/, '') + 'K';
  return sign + commas(a);
}

export function time(seconds) {
  seconds = Math.max(0, Math.floor(seconds));
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const s = seconds % 60;
  const pad = (x) => String(x).padStart(2, '0');
  return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${m}:${pad(s)}`;
}

export function ordinal(n) {
  const mod100 = n % 100;
  let suffix = 'th';
  if (mod100 < 11 || mod100 > 13) suffix = { 1: 'st', 2: 'nd', 3: 'rd' }[n % 10] ?? 'th';
  return n + suffix;
}
