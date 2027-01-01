-- Better Auth: accounts and sign-ins.
-- This schema is private. Supabase's public API serves only "public", and its roles get no access here.
CREATE SCHEMA IF NOT EXISTS better_auth;

CREATE TABLE IF NOT EXISTS better_auth."user" (
  "id"            text PRIMARY KEY,
  "name"          text NOT NULL,
  "email"         text NOT NULL UNIQUE,
  "emailVerified" boolean NOT NULL,
  "image"         text,
  "createdAt"     timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"     timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS better_auth."session" (
  "id"        text PRIMARY KEY,
  "expiresAt" timestamptz NOT NULL,
  "token"     text NOT NULL UNIQUE,
  "createdAt" timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamptz NOT NULL,
  "ipAddress" text,
  "userAgent" text,
  "userId"    text NOT NULL REFERENCES better_auth."user" ("id") ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS better_auth."account" (
  "id"                    text PRIMARY KEY,
  "accountId"             text NOT NULL,
  "providerId"            text NOT NULL,
  "userId"                text NOT NULL REFERENCES better_auth."user" ("id") ON DELETE CASCADE,
  "accessToken"           text,
  "refreshToken"          text,
  "idToken"               text,
  "accessTokenExpiresAt"  timestamptz,
  "refreshTokenExpiresAt" timestamptz,
  "scope"                 text,
  "password"              text,
  "createdAt"             timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"             timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS better_auth."verification" (
  "id"         text PRIMARY KEY,
  "identifier" text NOT NULL,
  "value"      text NOT NULL,
  "expiresAt"  timestamptz NOT NULL,
  "createdAt"  timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"  timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS "session_userId_idx" ON better_auth."session" ("userId");
CREATE INDEX IF NOT EXISTS "account_userId_idx" ON better_auth."account" ("userId");
CREATE INDEX IF NOT EXISTS "verification_identifier_idx" ON better_auth."verification" ("identifier");

-- Moving from Clerk. Both functions go when Clerk does.
-- They hold one lock per account, so a copy that is under way cannot bring back a deleted account.
CREATE OR REPLACE FUNCTION better_auth.delete_user(p_id text)
RETURNS void LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(p_id, 0));
  DELETE FROM better_auth."user" WHERE id = p_id;
  DELETE FROM better_auth.account WHERE "providerId" = 'clerk' AND "accountId" = p_id;
END;
$$;

-- Copies one Clerk account. The newest details win, so it can be repeated or run out of order.
-- p_links holds Apple and Google IDs, such as 'apple:001234.abc'.
CREATE OR REPLACE FUNCTION better_auth.copy_clerk_user(
  p_id text, p_name text, p_email text, p_verified boolean,
  p_created timestamptz, p_updated timestamptz, p_banned boolean, p_links text[]
) RETURNS text LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  v_updated timestamptz;
  v_others integer;
  v_other text;
  v_same_person boolean;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(p_id, 0));
  IF EXISTS (SELECT 1 FROM public.account_deletion_requests
    WHERE user_hash = encode(sha256(convert_to(p_id, 'UTF8')), 'hex') AND expires_at > now()) THEN RETURN 'deleted'; END IF;
  SELECT "updatedAt" INTO v_updated FROM better_auth."user" WHERE id = p_id;
  IF v_updated > p_updated THEN RETURN 'newer_here'; END IF;
  IF p_banned THEN
    PERFORM better_auth.delete_user(p_id);
    RETURN 'banned';
  END IF;
  IF EXISTS (SELECT 1 FROM better_auth.account WHERE "providerId" = 'clerk' AND "accountId" = p_id) THEN RETURN 'linked'; END IF;
  IF p_email IS NULL THEN RETURN 'no_email'; END IF;
  -- Otherwise a stranger could sign up with someone's email, and the owner would later land in their account.
  IF NOT p_verified THEN RETURN 'unverified_email'; END IF;

  -- Does another account already have this email, or this Apple or Google ID? It is the same person if
  -- the ID matches or the email was proved here too. Clerk's own accounts ('user_...') are never joined.
  WITH linked AS (SELECT "userId" FROM better_auth.account WHERE "providerId" || ':' || "accountId" = ANY(p_links))
  SELECT count(*), min(u.id), bool_and(u.id NOT LIKE 'user\_%'
    AND (u.id IN (SELECT "userId" FROM linked) OR u."emailVerified"))
  INTO v_others, v_other, v_same_person
  FROM better_auth."user" u
  WHERE u.id <> p_id AND (u.email = p_email OR u.id IN (SELECT "userId" FROM linked));
  IF v_others = 1 AND v_same_person AND v_updated IS NULL THEN
    INSERT INTO better_auth.account(id, "accountId", "providerId", "userId", "updatedAt")
    VALUES ('clerk:' || p_id, p_id, 'clerk', v_other, p_updated);
    RETURN 'linked';
  ELSIF v_others > 0 THEN
    RETURN 'conflict';
  END IF;

  INSERT INTO better_auth."user" (id, name, email, "emailVerified", "createdAt", "updatedAt")
  VALUES (p_id, p_name, p_email, true, p_created, p_updated)
  ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, email = EXCLUDED.email, "emailVerified" = true, "updatedAt" = EXCLUDED."updatedAt";
  -- Links made here have other IDs and stay.
  DELETE FROM better_auth.account
  WHERE "userId" = p_id AND id LIKE 'clerk:%' AND NOT "providerId" || ':' || "accountId" = ANY(p_links);
  INSERT INTO better_auth.account(id, "accountId", "providerId", "userId", "updatedAt")
  SELECT 'clerk:' || link, substr(link, strpos(link, ':') + 1), split_part(link, ':', 1), p_id, p_updated
  FROM unnest(p_links) AS link
  WHERE NOT EXISTS (SELECT 1 FROM better_auth.account WHERE "providerId" || ':' || "accountId" = link);
  RETURN 'copied';
END;
$$;

-- The server's own login for sign-in. It reaches only what is granted here, not the rest of the database.
-- It cannot sign in until it gets a password, which is set by hand and never saved in Git.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'brickvalue_sign_in') THEN RETURN; END IF;
  CREATE ROLE brickvalue_sign_in;
  GRANT USAGE ON SCHEMA better_auth TO brickvalue_sign_in;
  GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA better_auth TO brickvalue_sign_in;
  GRANT SELECT ON public.account_deletion_requests TO brickvalue_sign_in;
  CREATE POLICY sign_in_reads ON public.account_deletion_requests FOR SELECT TO brickvalue_sign_in USING (true);
  -- Only its own limits: every key it counts starts with 'auth:'.
  GRANT SELECT, INSERT, UPDATE ON public.service_rate_limits TO brickvalue_sign_in;
  CREATE POLICY sign_in_counts ON public.service_rate_limits TO brickvalue_sign_in USING (key LIKE 'auth:%') WITH CHECK (key LIKE 'auth:%');
END;
$$;
