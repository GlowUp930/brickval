// Loaded into the test server by scripts/test-sign-in.mts. Calls to other computers go to the
// stand-in instead, so a test can never reach a live service.
const realFetch = globalThis.fetch;
globalThis.fetch = (input, init) => {
  const url = new URL(input instanceof Request ? input.url : input);
  if (url.hostname === "127.0.0.1" || url.hostname === "localhost") return realFetch(input, init);
  const local = `${process.env.STAND_IN_URL}/${url.hostname}${url.pathname}`;
  return realFetch(input instanceof Request ? new Request(local, input) : local, init);
};
