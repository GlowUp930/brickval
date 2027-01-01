"use client";

import { SignInButton } from "@clerk/nextjs";
import { appStoreUrl } from "@/lib/site";
import { useSignedOut } from "./useSignedOut";

/** The way forward for someone who can't scan yet: get the app or, if nobody is signed in, sign in. */
export function ProPrompt({ message }: { message: string | null }) {
  const signedOut = useSignedOut();
  // They were only asked to sign in, and now they have.
  if (!signedOut && !message) return null;

  return (
    <div className="text-sm">
      <p className="text-balance" style={{ color: "var(--red)" }}>{signedOut ? "The web scanner needs BrickValue Pro." : message}</p>
      <a
        href={appStoreUrl("scanner-pro")}
        className="inline-block py-3 font-semibold underline underline-offset-2"
        style={{ color: "var(--foreground)" }}
      >
        Get BrickValue on the App Store
      </a>
      {signedOut && (
        <p style={{ color: "var(--muted)" }}>
          Already have Pro?{" "}
          <SignInButton mode="modal">
            <button
              type="button"
              className="py-3 font-semibold underline underline-offset-2"
              style={{ color: "var(--foreground)" }}
            >
              Sign in
            </button>
          </SignInButton>
        </p>
      )}
    </div>
  );
}
