"use client";

import { useState } from "react";
import { ImageUploader } from "@/components/scan/ImageUploader";
import { ManualEntry } from "@/components/scan/ManualEntry";
import { UserButton } from "@clerk/nextjs";
import Link from "next/link";
import { motion } from "framer-motion";

export function ScanClient() {
  const [showManual, setShowManual] = useState(false);
  const [mode, setMode] = useState<"set" | "minifig">("minifig");
  const authEnabled = Boolean(process.env.NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY);

  return (
    <div className="flex flex-col items-center px-5 py-6 max-w-sm mx-auto w-full gap-8">
        {authEnabled ? (
          <div className="flex w-full justify-end"><UserButton /></div>
        ) : null}
        {!authEnabled ? (
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            className="w-full rounded-3xl p-6 flex flex-col gap-4 text-center"
            style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
          >
            <p className="text-2xl font-bold" style={{ color: "var(--foreground)" }}>
              Preview build
            </p>
            <p className="text-sm leading-relaxed" style={{ color: "var(--muted)" }}>
              Sign-in keys are not configured in this environment yet, so scanning is disabled here.
            </p>
            <p className="text-sm leading-relaxed" style={{ color: "var(--muted)" }}>
              Add the Clerk preview environment variables to test the full scan flow.
            </p>
            <Link
              href="/"
              className="inline-flex items-center justify-center rounded-2xl px-5 py-3 font-semibold"
              style={{ background: "var(--accent)", color: "var(--accent-fg)" }}
            >
              Back to home
            </Link>
          </motion.div>
        ) : (
          <>

            {/* Title */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              className="text-center"
            >
              <p className="text-3xl font-bold mb-2" style={{ color: "var(--foreground)" }}>
                {mode === "set" ? "Scan a set" : "Scan a minifigure"}
              </p>
              <p className="text-sm" style={{ color: "var(--muted)" }}>
                {mode === "set"
                  ? "Take a photo of the box or enter the set number manually."
                  : "Take a photo of your LEGO minifigure to get its current market value."}
              </p>
            </motion.div>

            {/* Mode toggle */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.05 }}
              className="flex w-full rounded-xl p-1 gap-1"
              style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
            >
              <button
                onClick={() => setMode("set")}
                className="flex-1 py-2 rounded-lg text-sm font-semibold transition-all"
                style={mode === "set"
                  ? { background: "var(--accent)", color: "var(--accent-fg)" }
                  : { color: "var(--muted)" }}
              >
                Set
              </button>
              <button
                onClick={() => setMode("minifig")}
                className="flex-1 py-2 rounded-lg text-sm font-semibold transition-all"
                style={mode === "minifig"
                  ? { background: "var(--accent)", color: "var(--accent-fg)" }
                  : { color: "var(--muted)" }}
              >
                Minifigure
              </button>
            </motion.div>

            {/* Upload card */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.1 }}
              className="w-full rounded-3xl p-6 flex flex-col gap-4"
              style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
            >
              <ImageUploader mode={mode} onManualEntry={() => setShowManual(true)} />
            </motion.div>

            {/* Divider + Manual entry — only shown for set mode */}
            {mode === "set" && (
              <>
                <div className="flex items-center gap-4 w-full">
                  <hr className="flex-1" style={{ borderColor: "var(--border)" }} />
                  <span className="text-xs font-medium" style={{ color: "var(--muted)" }}>or enter manually</span>
                  <hr className="flex-1" style={{ borderColor: "var(--border)" }} />
                </div>

                <motion.div
                  initial={{ opacity: 0, y: 20 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ delay: 0.2 }}
                  className="w-full"
                >
                  <ManualEntry />
                </motion.div>

                {showManual && (
                  <p className="text-xs text-center -mt-4" style={{ color: "var(--muted)" }}>
                    Can&apos;t find a number in the photo? Type it above.
                  </p>
                )}
              </>
            )}
          </>
        )}
    </div>
  );
}
