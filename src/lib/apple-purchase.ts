import { verify, X509Certificate } from "node:crypto";

// Apple Root CA - G3
const APPLE_ROOT = new X509Certificate(Buffer.from([
  "MIICQzCCAcmgAwIBAgIILcX8iNLFS5UwCgYIKoZIzj0EAwMwZzEbMBkGA1UEAwwSQXBwbGUgUm9vdCBDQSAtIEczMSYwJAYDVQQL",
  "DB1BcHBsZSBDZXJ0aWZpY2F0aW9uIEF1dGhvcml0eTETMBEGA1UECgwKQXBwbGUgSW5jLjELMAkGA1UEBhMCVVMwHhcNMTQwNDMw",
  "MTgxOTA2WhcNMzkwNDMwMTgxOTA2WjBnMRswGQYDVQQDDBJBcHBsZSBSb290IENBIC0gRzMxJjAkBgNVBAsMHUFwcGxlIENlcnRp",
  "ZmljYXRpb24gQXV0aG9yaXR5MRMwEQYDVQQKDApBcHBsZSBJbmMuMQswCQYDVQQGEwJVUzB2MBAGByqGSM49AgEGBSuBBAAiA2IA",
  "BJjpLz1AcqTtkyJygRMc3RCV8cWjTnHcFBbZDuWmBSp3ZHtfTjjTuxxEtX/1H7YyYl3J6YRbTzBPEVoA/VhYDKX1DyxNB0cTddqX",
  "l5dvMVztK517IDvYuVTZXpmkOlEKMaNCMEAwHQYDVR0OBBYEFLuw3qFYM4iapIqZ3r6966/ayySrMA8GA1UdEwEB/wQFMAMBAf8w",
  "DgYDVR0PAQH/BAQDAgEGMAoGCCqGSM49BAMDA2gAMGUCMQCD6cHEFl4aXTQY2e3v9GwOAEZLuN+yRhHFD/3meoyhpmvOwgPUnPWT",
  "xnS4at+qIxUCMG1mihDK1A3UT82NQz60imOlM27jbdoXt2QfyFMm+YhidDkLF1vLUagM6BgD56KyKA==",
].join(""), "base64"));
// Apple marks the certificates that may sign App Store purchases: 1.2.840.113635.100.6.11.1 and .6.2.1.
// Its root also covers certificates that belong to developers, so the chain alone proves nothing.
const APP_STORE_MARKER = Buffer.from("060a2a864886f76364060b01", "hex");
const INTERMEDIATE_MARKER = Buffer.from("060a2a864886f76364060201", "hex");
// Apple keeps a subscription active for up to 28 days while it retries a failed payment.
const BILLING_RETRY_MS = 28 * 86_400_000;

/** The subscription ID in a purchase record from StoreKit. Null unless Apple signed it for this app and it is active. */
export function verifiedSubscriptionID(signedPurchase: string, now = Date.now(), root = APPLE_ROOT): string | null {
  try {
    const [header, payload, signature] = signedPurchase.split(".");
    const { alg, x5c } = JSON.parse(Buffer.from(header, "base64url").toString());
    if (alg !== "ES256") return null;
    const [leaf, intermediate] = [x5c[0], x5c[1]].map((value: string) => new X509Certificate(Buffer.from(value, "base64")));
    if (!intermediate.ca || !intermediate.checkIssued(root) || !intermediate.verify(root.publicKey)) return null;
    if (!leaf.checkIssued(intermediate) || !leaf.verify(intermediate.publicKey)) return null;
    if (!leaf.raw.includes(APP_STORE_MARKER) || !intermediate.raw.includes(INTERMEDIATE_MARKER)) return null;
    if (leaf.publicKey.asymmetricKeyType !== "ec") return null;
    if (!verify("sha256", Buffer.from(`${header}.${payload}`),
      { key: leaf.publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(signature, "base64url"))) return null;

    const purchase = JSON.parse(Buffer.from(payload, "base64url").toString());
    const signedInLifetime = [leaf, intermediate].every((certificate) =>
      purchase.signedDate >= Date.parse(certificate.validFrom) && purchase.signedDate <= Date.parse(certificate.validTo));
    const active = purchase.bundleId === "com.brickval.app"
      && purchase.type === "Auto-Renewable Subscription"
      // TestFlight and App Review buy in the sandbox.
      && ["Production", "Sandbox"].includes(purchase.environment)
      && !purchase.revocationDate
      && purchase.expiresDate + BILLING_RETRY_MS > now;
    return (signedInLifetime && active && purchase.originalTransactionId) || null;
  } catch {
    return null;
  }
}
