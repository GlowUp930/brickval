import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createPrivateKey, sign, X509Certificate } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test, { after } from "node:test";

import { verifiedSubscriptionID } from "../src/lib/apple-purchase";

// A stand-in for Apple's certificate chain: root, then intermediate, then the App Store's signing certificate.
const LEAF_MARKER = "1.2.840.113635.100.6.11.1=DER:05:00";
const INTERMEDIATE_MARKER = "1.2.840.113635.100.6.2.1=DER:05:00";
const dir = mkdtempSync(join(tmpdir(), "apple-purchase-"));
after(() => rmSync(dir, { recursive: true, force: true }));
const file = (name: string) => join(dir, name);
const openssl = (...args: string[]) => execFileSync("openssl", args, { cwd: dir, stdio: "pipe" });

function key(name: string, type: "ec" | "rsa" = "ec") {
  if (type === "ec") openssl("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", `${name}.key`);
  else openssl("genrsa", "-out", `${name}.key`, "2048");
}

function root(name: string, subject = name) {
  key(name);
  writeFileSync(file(`${name}.cnf`), `[req]\ndistinguished_name=dn\nx509_extensions=ca\n[dn]\n[ca]\nbasicConstraints=critical,CA:TRUE\n`);
  openssl("req", "-x509", "-new", "-key", `${name}.key`, "-subj", `/CN=${subject}`, "-days", "3650", "-config", `${name}.cnf`, "-out", `${name}.pem`);
}

function issue(name: string, issuer: string, extensions: string[], type: "ec" | "rsa" = "ec", subject = name) {
  key(name, type);
  writeFileSync(file(`${name}.cnf`), `[req]\ndistinguished_name=dn\n[dn]\n`);
  openssl("req", "-new", "-key", `${name}.key`, "-subj", `/CN=${subject}`, "-config", `${name}.cnf`, "-out", `${name}.csr`);
  writeFileSync(file(`${name}.ext`), extensions.join("\n") + "\n");
  openssl("x509", "-req", "-in", `${name}.csr`, "-CA", `${issuer}.pem`, "-CAkey", `${issuer}.key`, "-CAcreateserial",
    "-days", "3650", "-sha256", "-extfile", `${name}.ext`, "-out", `${name}.pem`);
}

root("apple");
issue("intermediate", "apple", ["basicConstraints=critical,CA:TRUE", INTERMEDIATE_MARKER]);
issue("app-store", "intermediate", ["basicConstraints=CA:FALSE", LEAF_MARKER]);

const certificate = (name: string) => new X509Certificate(readFileSync(file(`${name}.pem`)));
const APPLE = certificate("apple");
const NOW = Date.now() + 60_000;
const DAY = 86_400_000;
const purchase = {
  originalTransactionId: "2000000123456789",
  transactionId: "2000000987654321",
  bundleId: "com.brickval.app",
  productId: "com.brickval.app.pro.yearly",
  type: "Auto-Renewable Subscription",
  environment: "Production",
  signedDate: NOW,
  expiresDate: NOW + 30 * DAY,
};

function signed(payload: object, chain = ["app-store", "intermediate", "apple"], header: object = {}) {
  const part = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");
  const body = `${part({ alg: "ES256", x5c: chain.map((name) => certificate(name).raw.toString("base64")), ...header })}.${part(payload)}`;
  const signature = sign("sha256", Buffer.from(body), {
    key: createPrivateKey(readFileSync(file(`${chain[0]}.key`))), dsaEncoding: "ieee-p1363",
  });
  return `${body}.${signature.toString("base64url")}`;
}

const check = (value: string) => verifiedSubscriptionID(value, NOW, APPLE);

test("an active purchase signed by Apple gives its subscription ID", () => {
  assert.equal(check(signed(purchase)), "2000000123456789");
  assert.equal(check(signed({ ...purchase, environment: "Sandbox" })), "2000000123456789");
});

test("a purchase Apple did not sign is refused", () => {
  const [header, , signature] = signed(purchase).split(".");
  const forged = Buffer.from(JSON.stringify({ ...purchase, originalTransactionId: "1" })).toString("base64url");
  assert.equal(check(`${header}.${forged}.${signature}`), null);
  // The real, pinned Apple certificate must refuse the stand-in chain.
  assert.equal(verifiedSubscriptionID(signed(purchase), NOW), null);

  // An impostor can copy every name in Apple's chain, but not Apple's signatures.
  const unlinked = "authorityKeyIdentifier=none";
  root("impostor", "apple");
  issue("impostor-intermediate", "impostor", ["basicConstraints=critical,CA:TRUE", INTERMEDIATE_MARKER, unlinked], "ec", "intermediate");
  issue("impostor-store", "impostor-intermediate", ["basicConstraints=CA:FALSE", LEAF_MARKER, unlinked]);
  assert.equal(check(signed(purchase, ["impostor-store", "impostor-intermediate", "apple"])), null);
  assert.equal(check(signed(purchase, ["impostor-store", "intermediate", "apple"])), null);
});

test("other certificates that Apple issues cannot sign a purchase", () => {
  // Apple's root also covers certificates it gives to developers, such as those for Apple Pay.
  issue("developer", "intermediate", ["basicConstraints=CA:FALSE"]);
  assert.equal(check(signed(purchase, ["developer", "intermediate", "apple"])), null);
  issue("other-intermediate", "apple", ["basicConstraints=critical,CA:TRUE"]);
  issue("other-store", "other-intermediate", ["basicConstraints=CA:FALSE", LEAF_MARKER]);
  assert.equal(check(signed(purchase, ["other-store", "other-intermediate", "apple"])), null);
  issue("not-an-authority", "apple", ["basicConstraints=CA:FALSE", INTERMEDIATE_MARKER]);
  issue("under-non-authority", "not-an-authority", ["basicConstraints=CA:FALSE", LEAF_MARKER]);
  assert.equal(check(signed(purchase, ["under-non-authority", "not-an-authority", "apple"])), null);
  issue("rsa-store", "intermediate", ["basicConstraints=CA:FALSE", LEAF_MARKER], "rsa");
  assert.equal(check(signed(purchase, ["rsa-store", "intermediate", "apple"])), null);
  // Signed outside the certificates' lifetime.
  assert.equal(check(signed({ ...purchase, signedDate: NOW + 4000 * DAY })), null);
});

test("a purchase from another app, a refund, or another kind of purchase is refused", () => {
  assert.equal(check(signed({ ...purchase, bundleId: "com.example.other" })), null);
  assert.equal(check(signed({ ...purchase, revocationDate: NOW - DAY })), null);
  assert.equal(check(signed({ ...purchase, type: "Consumable" })), null);
  assert.equal(check(signed({ ...purchase, environment: "Xcode" })), null);
  assert.equal(check(signed({ ...purchase, originalTransactionId: "" })), null);
});

test("a lapsed purchase works only as long as Apple can still be retrying the payment", () => {
  assert.equal(check(signed({ ...purchase, expiresDate: NOW - 27 * DAY })), "2000000123456789");
  assert.equal(check(signed({ ...purchase, expiresDate: NOW - 29 * DAY })), null);
  assert.equal(check(signed({ ...purchase, expiresDate: undefined })), null);
});

test("anything malformed is refused without throwing", () => {
  for (const value of ["", "a", "a.b.c", "..", "e30.e30.e30", signed(purchase).slice(0, -4)]) assert.equal(check(value), null);
  assert.equal(check(signed(purchase, undefined, { alg: "none" })), null);
  assert.equal(check(signed(purchase, undefined, { x5c: [] })), null);
  assert.equal(check(signed(purchase, undefined, { x5c: "text" })), null);
});
