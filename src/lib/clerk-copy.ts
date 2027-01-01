import type { UserJSON } from "@clerk/nextjs/server";
import type { Pool } from "pg";

// Moving from Clerk: what we keep from each account. This file goes when Clerk does.

/** The parts of a Clerk account that move. Apple and Google count only if Clerk verified them. */
export function clerkDetails(user: UserJSON) {
  const primary = user.email_addresses.find(({ id }) => id === user.primary_email_address_id);
  const accounts = user.external_accounts.map(({ provider, provider_user_id, verification }) =>
    ({ provider: provider.replace("oauth_", ""), id: provider_user_id, verified: verification?.status === "verified" && Boolean(provider_user_id) }));
  const movable = accounts.filter(({ provider }) => provider === "apple" || provider === "google");
  return {
    name: [user.first_name, user.last_name].filter(Boolean).join(" "),
    email: primary?.email_address.toLowerCase() ?? null,
    emailVerified: primary?.verification?.status === "verified",
    links: movable.filter(({ verified }) => verified).map(({ provider, id }) => `${provider}:${id}`),
    hasUnverifiedLink: movable.some(({ verified }) => !verified),
    otherProviders: accounts.filter((account) => !movable.includes(account)).map(({ provider }) => provider),
  };
}

export type CopyResult = "copied" | "linked" | "newer_here" | "deleted" | "banned" | "no_email" | "unverified_email" | "conflict";

/** Copies one Clerk account. Safe to repeat. "conflict" means someone else has the email, Apple ID or Google ID. */
export async function copyClerkUser(database: Pool, user: UserJSON): Promise<CopyResult> {
  const { name, email, emailVerified, links } = clerkDetails(user);
  const { rows } = await database.query("SELECT better_auth.copy_clerk_user($1, $2, $3, $4, $5, $6, $7, $8) AS result",
    [user.id, name, email, emailVerified, new Date(user.created_at), new Date(user.updated_at), user.banned, links]);
  return rows[0].result;
}
