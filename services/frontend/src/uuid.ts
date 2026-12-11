/**
 * A random (version 4) UUID. crypto.randomUUID exists only in secure contexts (HTTPS or
 * localhost), so a page opened over plain HTTP on another host (the live demo's
 * http://<host>:8080, `make cluster-up EXPOSE=1`) has none; crypto.getRandomValues works in
 * every context.
 */
export interface RandomSource {
  randomUUID?: () => string;
  getRandomValues(a: Uint8Array<ArrayBuffer>): Uint8Array<ArrayBuffer>;
}

export function uuidV4(c: RandomSource = crypto): string {
  if (typeof c.randomUUID === 'function') return c.randomUUID();
  const b = c.getRandomValues(new Uint8Array(16));
  b[6] = (b[6] & 0x0f) | 0x40; // version 4
  b[8] = (b[8] & 0x3f) | 0x80; // variant 10xx
  const h = Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}
