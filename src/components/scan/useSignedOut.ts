"use client";

import { useAuth } from "@clerk/nextjs";

function useClerkSignedOut() {
  return useAuth().isSignedIn === false;
}

/** True once Clerk confirms that nobody is signed in. Without Clerk's keys its hooks throw, so they are not called. */
export const useSignedOut = process.env.NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY ? useClerkSignedOut : () => false;
