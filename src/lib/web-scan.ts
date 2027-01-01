/** What a web scan or lookup found, or what to tell the visitor instead. */
type ScanReply<T> = { data: T } | { error: string; needsPro: boolean };

/** Sends a photo or a set number to the server. Both use this, so both handle the paywall the same way. */
export async function sendScan<T>(url: string, init: RequestInit): Promise<ScanReply<T>> {
  try {
    const res = await fetch(url, init);
    const data = await res.json().catch(() => ({}));
    if (res.ok) return { data };
    return {
      error: data.message ?? "Something went wrong. Please try again.",
      needsPro: res.status === 402,
    };
  } catch {
    return { error: "Network error. Check your connection and try again.", needsPro: false };
  }
}
