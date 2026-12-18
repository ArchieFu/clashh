/** Common, side-effect-free subscription policy for manual and scheduled checks. */
export const SUBSCRIPTION_CHECK_INTERVAL_MS: number = 24 * 60 * 60 * 1000;

export interface ParsedQuota {
  upload: number;
  download: number;
  total: number;
  expire: number;
}

/** Parse known counters only; never retain the raw service header. */
export function parseSubscriptionQuota(headers: Object): ParsedQuota | undefined {
  const fields = headers as Record<string, Object | undefined>;
  const names = Object.keys(fields).filter((key: string): boolean => key.toLowerCase() === 'subscription-userinfo');
  if (names.length !== 1) return undefined;
  const header = fields[names[0]];
  if (typeof header !== 'string' || header.length > 1024) return undefined;
  const values = new Map<string, number>();
  const parts = header.split(';');
  for (let i = 0; i < parts.length; i++) {
    const part = parts[i].trim();
    const separator = part.indexOf('=');
    if (separator <= 0) continue;
    const key = part.substring(0, separator).trim().toLowerCase();
    if (key !== 'upload' && key !== 'download' && key !== 'total' && key !== 'expire') continue;
    const raw = part.substring(separator + 1).trim();
    const value = Number(raw);
    if (values.has(key) || !/^\d{1,16}$/.test(raw) || !Number.isSafeInteger(value)) return undefined;
    values.set(key, value);
  }
  const upload = values.get('upload') ?? 0;
  const download = values.get('download') ?? 0;
  // A partial counter is unknown, not a zero-usage plan.
  const total = values.has('upload') && values.has('download') ? values.get('total') ?? 0 : 0;
  const reportedExpiry = values.get('expire') ?? 0;
  // This response field is seconds since Unix epoch; don't guess millisecond units.
  const expire = reportedExpiry <= 253402300799 ? reportedExpiry : 0;
  if (total <= 0 && expire <= 0) return undefined;
  return { upload, download, total, expire };
}

export function shouldCheckSubscription(lastCheckAt: number | undefined, now: number): boolean {
  return lastCheckAt === undefined || lastCheckAt <= 0 ||
    lastCheckAt > now || now - lastCheckAt >= SUBSCRIPTION_CHECK_INTERVAL_MS;
}

/** One FIFO for both ProfileRepository reads and mutations in the UI process. */
export class ProfileOperationQueue {
  private tail: Promise<void> = Promise.resolve();

  run<T>(operation: () => Promise<T>): Promise<T> {
    const result = this.tail.then(operation);
    this.tail = result.then((): void => {}, (): void => {});
    return result;
  }
}
