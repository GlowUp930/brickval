"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { AnimatePresence } from "framer-motion";
import { LegoLoader } from "@/components/LegoLoader";
import { sendScan } from "@/lib/web-scan";
import { ProPrompt } from "./ProPrompt";
import { useSignedOut } from "./useSignedOut";

export function ManualEntry() {
  const [value, setValue] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [needsPro, setNeedsPro] = useState(false);
  const [loading, setLoading] = useState(false);
  const router = useRouter();
  const signedOut = useSignedOut();

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    const cleaned = value.trim().replace(/[^0-9]/g, "");
    if (cleaned.length < 4) {
      setError("Set numbers are at least 4 digits.");
      return;
    }
    setError(null);
    setNeedsPro(signedOut);
    // Result pages need a sign-in, so ask for it before the lookup, not after.
    if (signedOut) return;
    setLoading(true);
    const reply = await sendScan("/api/lookup", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ setNumber: cleaned, mode: "set" }),
    });
    if ("error" in reply) {
      setError(reply.error);
      setNeedsPro(reply.needsPro);
      setLoading(false);
      return;
    }
    router.push(`/result/${cleaned}`);
  }

  return (
    <>
      <AnimatePresence>
        {loading && <LegoLoader message={`Looking up set #${value.trim()}...`} />}
      </AnimatePresence>

      <form onSubmit={handleSubmit} className="w-full flex flex-col gap-3">
        <label className="text-xs" htmlFor="set-number" style={{ color: "var(--muted)" }}>
          Set number
        </label>
        <p className="text-xs" style={{ color: "var(--muted)" }}>
          Have an assembled set? The set number is on the first or last page of the instruction booklet.
        </p>
        <div className="flex gap-3">
          <input
            id="set-number"
            type="text"
            inputMode="numeric"
            pattern="[0-9]*"
            placeholder="e.g. 42151"
            value={value}
            onChange={(e) => { setValue(e.target.value.replace(/[^0-9]/g, "")); setError(null); setNeedsPro(false); }}
            maxLength={8}
            disabled={loading}
            className="flex-1 px-4 py-3 rounded-xl text-sm font-medium focus:outline-none transition-all disabled:opacity-50"
            style={{
              background: "var(--surface)",
              color: "var(--foreground)",
              border: "1px solid var(--border)",
            }}
            onFocus={(e) => { e.target.style.borderColor = "var(--accent)"; e.target.style.boxShadow = "0 0 0 2px rgba(245,197,24,0.15)"; }}
            onBlur={(e) => { e.target.style.borderColor = "var(--border)"; e.target.style.boxShadow = "none"; }}
          />
          <button
            type="submit"
            disabled={value.trim().length < 4 || loading}
            className="px-6 py-3 rounded-full font-bold text-sm transition-all active:scale-95 disabled:opacity-40 disabled:cursor-not-allowed"
            style={{ background: "var(--accent)", color: "var(--accent-fg)" }}
          >
            Look up
          </button>
        </div>
        {needsPro
          ? <ProPrompt message={error} />
          : error && <p className="text-sm" style={{ color: "var(--red)" }}>{error}</p>}
      </form>
    </>
  );
}
