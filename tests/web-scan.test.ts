import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { sendScan } from "../src/lib/web-scan";

const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

function serverReplies(status: number, body: string) {
  globalThis.fetch = async () => new Response(body, { status });
}

test("a scan refused for lack of Pro is marked, so the page can offer a way to get it", async () => {
  serverReplies(402, JSON.stringify({ error: "paywall", message: "Subscribe to BrickValue Pro to continue." }));
  assert.deepEqual(await sendScan("/api/identify", { method: "POST" }), {
    error: "Subscribe to BrickValue Pro to continue.",
    needsPro: true,
  });
});

test("any other refusal shows the server's message and does not mention Pro", async () => {
  serverReplies(429, JSON.stringify({ error: "rate_limited", message: "Please try again later." }));
  assert.deepEqual(await sendScan("/api/lookup", { method: "POST" }), {
    error: "Please try again later.",
    needsPro: false,
  });
});

test("an error page that is not JSON still gives a clear message", async () => {
  serverReplies(504, "<html>Gateway timeout</html>");
  assert.deepEqual(await sendScan("/api/identify", { method: "POST" }), {
    error: "Something went wrong. Please try again.",
    needsPro: false,
  });
});

test("a lost connection is reported as one", async () => {
  globalThis.fetch = async () => { throw new TypeError("Failed to fetch"); };
  assert.deepEqual(await sendScan("/api/identify", { method: "POST" }), {
    error: "Network error. Check your connection and try again.",
    needsPro: false,
  });
});

test("an accepted scan returns what the server found", async () => {
  serverReplies(200, JSON.stringify({ set_number: "10307" }));
  assert.deepEqual(await sendScan("/api/identify", { method: "POST" }), { data: { set_number: "10307" } });
});
