"use client";

import { useState } from "react";
import { ImageUploader } from "@/components/scan/ImageUploader";
import { ManualEntry } from "@/components/scan/ManualEntry";
import { SignInButton, UserButton, useAuth } from "@clerk/nextjs";
import { motion } from "framer-motion";

export function ScanExperience({
  defaultMode = "minifig",
}: {
  defaultMode?: "set" | "minifig";
}) {
  const [showManual, setShowManual] = useState(false);
  const [mode, setMode] = useState<"set" | "minifig">(defaultMode);
  const clerkEnabled = Boolean(process.env.NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY);

  return (
    <div className="flex w-full max-w-lg flex-col items-center gap-8">
      {clerkEnabled ? <ScanAuthBar /> : null}

      <div className="text-center">
        <p className="text-sm" style={{ color: "var(--muted)" }}>
          {mode === "set"
            ? "Photograph the box, or type the set number."
            : "Photograph one minifigure on a plain background."}
        </p>
      </div>

      <div
        className="flex w-full rounded-xl p-1 gap-1"
        style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
      >
        <button
          type="button"
          onClick={() => setMode("minifig")}
          className="flex-1 py-2 rounded-lg text-sm font-semibold transition-all"
          style={
            mode === "minifig"
              ? { background: "var(--accent)", color: "var(--accent-fg)" }
              : { color: "var(--muted)" }
          }
        >
          Minifigure
        </button>
        <button
          type="button"
          onClick={() => setMode("set")}
          className="flex-1 py-2 rounded-lg text-sm font-semibold transition-all"
          style={
            mode === "set"
              ? { background: "var(--accent)", color: "var(--accent-fg)" }
              : { color: "var(--muted)" }
          }
        >
          Set
        </button>
      </div>

      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        className="w-full rounded-3xl p-6 flex flex-col gap-4"
        style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
      >
        <ImageUploader mode={mode} onManualEntry={() => setShowManual(true)} />
      </motion.div>

      {mode === "set" && (
        <>
          <div className="flex items-center gap-4 w-full">
            <hr className="flex-1" style={{ borderColor: "var(--border)" }} />
            <span className="text-xs font-medium" style={{ color: "var(--muted)" }}>
              or enter the set number
            </span>
            <hr className="flex-1" style={{ borderColor: "var(--border)" }} />
          </div>
          <div className="w-full">
            <ManualEntry />
          </div>
          {showManual && (
            <p className="text-xs text-center -mt-4" style={{ color: "var(--muted)" }}>
              Can&apos;t find a number in the photo? Type it above.
            </p>
          )}
        </>
      )}
    </div>
  );
}

function ScanAuthBar() {
  const { isSignedIn } = useAuth();
  return (
    <div className="flex w-full items-center justify-end">
      {isSignedIn ? (
        <UserButton />
      ) : (
        <SignInButton mode="modal">
          <button
            type="button"
            className="rounded-full px-4 py-2 text-sm font-semibold"
            style={{ background: "var(--surface)", border: "1px solid var(--border)" }}
          >
            Sign in
          </button>
        </SignInButton>
      )}
    </div>
  );
}
