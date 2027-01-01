-- BrickVal — Supabase Schema
-- Run this in the Supabase SQL editor for your project.

-- ============================================================
-- TABLES
-- ============================================================

CREATE TABLE IF NOT EXISTS users (
  id              text PRIMARY KEY,        -- Clerk userId
  scans_used      int DEFAULT 0 NOT NULL,
  is_pro          boolean DEFAULT false NOT NULL,
  hit_paywall_at  timestamp,               -- first time user hit the 5-scan gate
  bulk_intro_grandfathered boolean DEFAULT false NOT NULL,
  bulk_intro_installation_hash text,
  created_at      timestamp DEFAULT now() NOT NULL
);

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS bulk_intro_grandfathered boolean NOT NULL DEFAULT false;

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS bulk_intro_installation_hash text;

CREATE UNIQUE INDEX IF NOT EXISTS users_bulk_intro_installation_hash_idx
  ON users (bulk_intro_installation_hash)
  WHERE bulk_intro_installation_hash IS NOT NULL;

UPDATE users
SET bulk_intro_grandfathered = true
WHERE bulk_intro_grandfathered = false
  AND created_at < timestamp '2026-08-28 00:00:00';

CREATE TABLE IF NOT EXISTS referral_codes (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_user_id  text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code              text NOT NULL UNIQUE,
  active            boolean NOT NULL DEFAULT true,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS referral_codes_referrer_idx
  ON referral_codes (referrer_user_id, active);

CREATE UNIQUE INDEX IF NOT EXISTS referral_codes_one_active_per_referrer_idx
  ON referral_codes (referrer_user_id)
  WHERE active = true;

CREATE TABLE IF NOT EXISTS referral_attributions (
  id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  referral_code_id     uuid NOT NULL REFERENCES referral_codes(id) ON DELETE CASCADE,
  referrer_user_id     text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  referred_user_id     text NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  status               text NOT NULL CHECK (status IN ('claimed', 'qualified', 'rejected')),
  claimed_at           timestamptz NOT NULL DEFAULT now(),
  qualified_at         timestamptz,
  qualification_reason text,
  installation_hash    text
);

ALTER TABLE referral_attributions
  ADD COLUMN IF NOT EXISTS installation_hash text;

CREATE INDEX IF NOT EXISTS referral_attributions_referrer_idx
  ON referral_attributions (referrer_user_id, status);

CREATE UNIQUE INDEX IF NOT EXISTS referral_attributions_installation_idx
  ON referral_attributions (installation_hash)
  WHERE installation_hash IS NOT NULL;

CREATE TABLE IF NOT EXISTS referral_rewards (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_user_id  text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  milestone         text NOT NULL,
  quantity          integer NOT NULL CHECK (quantity > 0),
  granted_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (referrer_user_id, milestone)
);

CREATE TABLE IF NOT EXISTS referral_credit_ledger (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  amount              integer NOT NULL CHECK (amount <> 0),
  reason              text NOT NULL,
  source_referral_id  uuid REFERENCES referral_attributions(id) ON DELETE SET NULL,
  created_at          timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS referral_credit_ledger_user_idx
  ON referral_credit_ledger (user_id, created_at);

CREATE TABLE IF NOT EXISTS notification_devices (
  device_id               text PRIMARY KEY,
  apns_token              text NOT NULL,
  environment             text NOT NULL CHECK (environment IN ('sandbox', 'production')),
  language_code           text DEFAULT 'en',
  app_user_id             text,
  clerk_user_id           text,
  access_cohort           text,
  account_alerts_enabled  boolean NOT NULL DEFAULT false,
  enabled                 boolean NOT NULL DEFAULT true,
  last_seen_at            timestamptz NOT NULL DEFAULT now(),
  created_at              timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS notification_devices_app_user_idx
  ON notification_devices (app_user_id, enabled, account_alerts_enabled);

CREATE TABLE IF NOT EXISTS product_feedback (
  id                     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  survey_type            text NOT NULL CHECK (survey_type IN ('post_purchase', 'pmf', 'cancellation')),
  dedupe_key             text NOT NULL UNIQUE,
  clerk_user_id          text,
  anonymous_id           text,
  post_purchase_reason   text,
  post_purchase_reasons  text[],
  acquisition_source     text,
  pmf_sentiment          text,
  pmf_benefit            text,
  pmf_benefits           text[],
  pmf_missing            text,
  pmf_improvements       text[],
  cancellation_reason    text,
  cancellation_reasons   text[],
  additional_text        text,
  access_cohort          text,
  product_id             text,
  is_trial               boolean,
  successful_scan_count  integer NOT NULL DEFAULT 0 CHECK (successful_scan_count >= 0),
  app_version            text,
  app_build              text,
  created_at             timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS product_feedback_type_created_at_idx
  ON product_feedback (survey_type, created_at DESC);

CREATE TABLE IF NOT EXISTS user_feature_usage (
  user_id    text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  feature    text NOT NULL CHECK (feature IN ('single_scan', 'bulk_scan')),
  period_key text NOT NULL,
  uses       int NOT NULL DEFAULT 0 CHECK (uses >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, feature, period_key)
);

ALTER TABLE user_feature_usage ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS api_cache (
  cache_key   text PRIMARY KEY,            -- e.g. "brickset:75192", "fx:EUR-USD-AUD"
  data        jsonb NOT NULL,
  expires_at  timestamp NOT NULL
);

CREATE TABLE IF NOT EXISTS market_snapshots (
  item_type        text NOT NULL CHECK (item_type IN ('minifig')),
  item_id          text NOT NULL,
  payload          jsonb NOT NULL,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  refreshing_until timestamptz,
  PRIMARY KEY (item_type, item_id)
);

CREATE TABLE IF NOT EXISTS service_monthly_usage (
  service      text NOT NULL,
  period_start date NOT NULL,
  used         integer NOT NULL DEFAULT 0 CHECK (used >= 0),
  PRIMARY KEY (service, period_start)
);

CREATE TABLE IF NOT EXISTS service_rate_limits (
  key          text PRIMARY KEY,
  window_start timestamptz NOT NULL,
  used         integer NOT NULL DEFAULT 0 CHECK (used >= 0)
);

CREATE TABLE IF NOT EXISTS scan_feedback (
  id                     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  outcome                text NOT NULL CHECK (outcome IN ('matched', 'brickognize-rejected', 'gallery-recovery', 'low-confidence')),
  detector_model_version text NOT NULL,
  detector_confidence    double precision,
  brickognize_id         text,
  brickognize_score      double precision,
  detect_ms              integer,
  identify_ms            integer,
  pricing_ms             integer,
  total_ms               integer,
  image_path             text,
  reviewed               boolean NOT NULL DEFAULT false,
  created_at             timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS scan_feedback_review_idx
  ON scan_feedback (reviewed, created_at);

INSERT INTO storage.buckets (id, name, public)
VALUES ('scan-feedback', 'scan-feedback', false)
ON CONFLICT (id) DO NOTHING;

-- Index for efficient TTL cleanup queries
CREATE INDEX IF NOT EXISTS api_cache_expires_at_idx ON api_cache (expires_at);

CREATE TABLE IF NOT EXISTS waitlist (
  email      text PRIMARY KEY,
  created_at timestamp DEFAULT now() NOT NULL
);

ALTER TABLE waitlist ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================

ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE api_cache ENABLE ROW LEVEL SECURITY;
ALTER TABLE market_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_monthly_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_rate_limits ENABLE ROW LEVEL SECURITY;
ALTER TABLE scan_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE referral_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE referral_attributions ENABLE ROW LEVEL SECURITY;
ALTER TABLE referral_rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE referral_credit_ledger ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION consume_monthly_service_quota(
  p_service text,
  p_limit integer,
  p_now timestamptz
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
DECLARE
  v_claimed boolean := false;
  v_period_start date := date_trunc('month', p_now)::date;
BEGIN
  INSERT INTO service_monthly_usage (service, period_start, used)
  VALUES (p_service, v_period_start, 1)
  ON CONFLICT (service, period_start)
  DO UPDATE SET used = service_monthly_usage.used + 1
  WHERE service_monthly_usage.used < p_limit
  RETURNING true INTO v_claimed;

  RETURN coalesce(v_claimed, false);
END;
$$;

CREATE OR REPLACE FUNCTION consume_service_rate_limit(
  p_key text,
  p_limit integer,
  p_now timestamptz,
  p_window_seconds integer
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
DECLARE
  v_claimed boolean := false;
BEGIN
  INSERT INTO service_rate_limits (key, window_start, used)
  VALUES (p_key, p_now, 1)
  ON CONFLICT (key)
  DO UPDATE SET
    window_start = CASE
      WHEN service_rate_limits.window_start <= p_now - make_interval(secs => p_window_seconds) THEN p_now
      ELSE service_rate_limits.window_start
    END,
    used = CASE
      WHEN service_rate_limits.window_start <= p_now - make_interval(secs => p_window_seconds) THEN 1
      ELSE service_rate_limits.used + 1
    END
  WHERE service_rate_limits.window_start <= p_now - make_interval(secs => p_window_seconds)
     OR service_rate_limits.used < p_limit
  RETURNING true INTO v_claimed;

  RETURN coalesce(v_claimed, false);
END;
$$;

CREATE OR REPLACE FUNCTION claim_market_snapshot_refresh(
  p_item_type text,
  p_item_id text,
  p_now timestamptz,
  p_refreshing_until timestamptz
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
DECLARE
  v_rows integer;
BEGIN
  UPDATE market_snapshots
  SET refreshing_until = p_refreshing_until
  WHERE item_type = p_item_type
    AND item_id = p_item_id
    AND (refreshing_until IS NULL OR refreshing_until <= p_now);

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows > 0;
END;
$$;

-- Service role key bypasses RLS — no public policies needed.
-- All server-side code uses SUPABASE_SERVICE_ROLE_KEY.

-- ============================================================
-- ATOMIC SCAN COUNTER FUNCTION
-- ============================================================
-- Handles the conditional increment atomically.
-- Never use read-then-write in application code.

CREATE OR REPLACE FUNCTION increment_scan(p_user_id text, p_free_limit int)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_scans_used int;
  v_is_pro     boolean;
BEGIN
  UPDATE users
  SET scans_used = CASE
    WHEN is_pro                      THEN scans_used + 1  -- pros always increment
    WHEN scans_used < p_free_limit   THEN scans_used + 1  -- free user within limit
    ELSE scans_used                                        -- free user at limit: no-op
  END
  WHERE id = p_user_id
  RETURNING scans_used, is_pro INTO v_scans_used, v_is_pro;

  -- If no row was updated (user doesn't exist yet), return denied
  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'allowed',     false,
      'scans_used',  0,
      'is_pro',      false
    );
  END IF;

  RETURN jsonb_build_object(
    'allowed',     v_is_pro OR v_scans_used <= p_free_limit,
    'scans_used',  v_scans_used,
    'is_pro',      v_is_pro
  );
END;
$$;

-- Atomically consumes a feature allowance. The period key is a UTC date for
-- daily scans and "lifetime" for the introductory bulk scan.
CREATE OR REPLACE FUNCTION consume_feature_usage(
  p_user_id text,
  p_feature text,
  p_period_key text,
  p_free_limit int
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_is_pro boolean;
  v_bulk_intro_grandfathered boolean;
  v_uses int;
  v_effective_limit int := p_free_limit;
BEGIN
  SELECT is_pro, bulk_intro_grandfathered
  INTO v_is_pro, v_bulk_intro_grandfathered
  FROM users
  WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('allowed', false, 'used', 0, 'is_pro', false);
  END IF;

  IF v_is_pro THEN
    RETURN jsonb_build_object('allowed', true, 'used', 0, 'is_pro', true);
  END IF;

  IF p_feature = 'bulk_scan' AND NOT COALESCE(v_bulk_intro_grandfathered, false) THEN
    v_effective_limit := 0;
  END IF;

  INSERT INTO user_feature_usage (user_id, feature, period_key, uses)
  VALUES (p_user_id, p_feature, p_period_key, 0)
  ON CONFLICT (user_id, feature, period_key) DO NOTHING;

  UPDATE user_feature_usage
  SET uses = uses + 1, updated_at = now()
  WHERE user_id = p_user_id
    AND feature = p_feature
    AND period_key = p_period_key
    AND uses < v_effective_limit
  RETURNING uses INTO v_uses;

  IF NOT FOUND THEN
    SELECT uses INTO v_uses
    FROM user_feature_usage
    WHERE user_id = p_user_id
      AND feature = p_feature
      AND period_key = p_period_key;
    RETURN jsonb_build_object('allowed', false, 'used', COALESCE(v_uses, 0), 'is_pro', false);
  END IF;

  RETURN jsonb_build_object('allowed', true, 'used', v_uses, 'is_pro', false);
END;
$$;

CREATE OR REPLACE FUNCTION claim_bulk_intro_grandfathering(
  p_user_id text,
  p_installation_hash text
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
DECLARE
  v_grandfathered boolean;
  v_existing_hash text;
  v_bulk_uses integer;
  v_created_at timestamp;
BEGIN
  IF p_installation_hash IS NULL OR length(trim(p_installation_hash)) = 0 THEN
    RETURN false;
  END IF;

  INSERT INTO users (id)
  VALUES (p_user_id)
  ON CONFLICT (id) DO NOTHING;

  SELECT bulk_intro_grandfathered, bulk_intro_installation_hash, created_at
  INTO v_grandfathered, v_existing_hash, v_created_at
  FROM users
  WHERE id = p_user_id
  FOR UPDATE;

  -- Eligibility is historical server state, never a fresh installation assertion.
  IF v_created_at >= timestamp '2026-08-28 00:00:00' THEN
    RETURN false;
  END IF;

  IF v_grandfathered THEN
    RETURN true;
  END IF;

  IF v_existing_hash IS NOT NULL THEN
    RETURN false;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM users
    WHERE bulk_intro_installation_hash = p_installation_hash
  ) THEN
    RETURN false;
  END IF;

  SELECT COALESCE(uses, 0)
  INTO v_bulk_uses
  FROM user_feature_usage
  WHERE user_id = p_user_id
    AND feature = 'bulk_scan'
    AND period_key = 'lifetime';

  IF COALESCE(v_bulk_uses, 0) > 0 THEN
    RETURN false;
  END IF;

  UPDATE users
  SET bulk_intro_grandfathered = true,
      bulk_intro_installation_hash = p_installation_hash
  WHERE id = p_user_id;

  RETURN true;
EXCEPTION
  WHEN unique_violation THEN
    RETURN false;
END;
$$;

CREATE OR REPLACE FUNCTION claim_referral_code(
  p_referred_user_id text,
  p_code text,
  p_installation_hash text
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_code_id uuid;
  v_referrer_user_id text;
  v_existing_status text;
  v_inserted integer;
BEGIN
  IF EXISTS (SELECT 1 FROM deleted_installations
      WHERE installation_hash=p_installation_hash AND expires_at > now()) THEN
    RETURN jsonb_build_object('claimed', false, 'status', 'installation_already_used');
  END IF;
  SELECT status
  INTO v_existing_status
  FROM referral_attributions
  WHERE referred_user_id = p_referred_user_id;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'claimed', false,
      'status', COALESCE(v_existing_status, 'already_claimed')
    );
  END IF;

  IF p_installation_hash IS NOT NULL
     AND EXISTS (
       SELECT 1
       FROM referral_attributions
       WHERE installation_hash = p_installation_hash
     ) THEN
    RETURN jsonb_build_object('claimed', false, 'status', 'installation_already_used');
  END IF;

  SELECT id, referrer_user_id
  INTO v_code_id, v_referrer_user_id
  FROM referral_codes
  WHERE code = upper(trim(p_code))
    AND active = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('claimed', false, 'status', 'invalid');
  END IF;

  IF v_referrer_user_id = p_referred_user_id THEN
    RETURN jsonb_build_object('claimed', false, 'status', 'self_referral');
  END IF;

  INSERT INTO users (id)
  VALUES (p_referred_user_id)
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO referral_attributions (
    referral_code_id,
    referrer_user_id,
    referred_user_id,
    status,
    installation_hash
  )
  VALUES (v_code_id, v_referrer_user_id, p_referred_user_id, 'claimed', p_installation_hash);

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  IF v_inserted = 0 THEN
    SELECT status
    INTO v_existing_status
    FROM referral_attributions
    WHERE referred_user_id = p_referred_user_id;
    RETURN jsonb_build_object(
      'claimed', false,
      'status', COALESCE(v_existing_status, 'already_claimed')
    );
  END IF;

  RETURN jsonb_build_object('claimed', true, 'status', 'claimed');
EXCEPTION
  WHEN unique_violation THEN
    IF p_installation_hash IS NOT NULL
       AND EXISTS (
         SELECT 1
         FROM referral_attributions
         WHERE installation_hash = p_installation_hash
       ) THEN
      RETURN jsonb_build_object('claimed', false, 'status', 'installation_already_used');
    END IF;
    RETURN jsonb_build_object('claimed', false, 'status', 'already_claimed');
END;
$$;

-- Keep the old RPC signature usable without making the three-argument
-- overload ambiguous for SQL callers.
CREATE OR REPLACE FUNCTION claim_referral_code(
  p_referred_user_id text,
  p_code text
)
RETURNS jsonb
LANGUAGE sql
AS $$
  SELECT claim_referral_code($1, $2, NULL::text);
$$;

CREATE OR REPLACE FUNCTION qualify_referral(
  p_referred_user_id text,
  p_reason text,
  p_goal integer DEFAULT 3,
  p_bonus_quantity integer DEFAULT 3
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_attribution referral_attributions%ROWTYPE;
  v_qualified_count integer;
  v_reward_rows integer;
BEGIN
  IF p_goal <> 3 OR p_bonus_quantity <> 3 OR p_reason <> 'onboarding_completed' THEN
    RAISE EXCEPTION 'Invalid referral milestone';
  END IF;

  SELECT * INTO v_attribution FROM referral_attributions
  WHERE referred_user_id = p_referred_user_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('qualified', false, 'status', 'not_claimed');
  END IF;

  -- Lock the referrer before the attribution, shared with credit consumption.
  -- The next statement sees any completion committed by a prior lock holder.
  PERFORM 1 FROM users WHERE id = v_attribution.referrer_user_id FOR UPDATE;
  SELECT * INTO v_attribution FROM referral_attributions
  WHERE referred_user_id = p_referred_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('qualified', false, 'status', 'not_claimed');
  END IF;
  IF v_attribution.status NOT IN ('claimed', 'qualified') THEN
    RETURN jsonb_build_object('qualified', false, 'status', v_attribution.status);
  END IF;

  UPDATE referral_attributions
  SET status = 'qualified', qualified_at = COALESCE(qualified_at, now()),
      qualification_reason = p_reason
  WHERE id = v_attribution.id;

  SELECT count(*)::integer
  INTO v_qualified_count
  FROM referral_attributions
  WHERE referrer_user_id = v_attribution.referrer_user_id
    AND status = 'qualified';

  INSERT INTO referral_rewards (referrer_user_id, milestone, quantity)
  SELECT v_attribution.referrer_user_id, '3_qualified', p_bonus_quantity
  WHERE v_qualified_count >= p_goal
  ON CONFLICT (referrer_user_id, milestone) DO NOTHING;

  GET DIAGNOSTICS v_reward_rows = ROW_COUNT;
  IF v_reward_rows = 1 THEN
    INSERT INTO referral_credit_ledger (
      user_id,
      amount,
      reason,
      source_referral_id
    )
    VALUES (
      v_attribution.referrer_user_id,
      p_bonus_quantity,
      'referral_reward_3_qualified',
      v_attribution.id
    );
  END IF;

  RETURN jsonb_build_object(
    'qualified', true,
    'already_qualified', v_attribution.status = 'qualified',
    'qualified_count', v_qualified_count,
    'reward_granted', v_reward_rows = 1
  );
END;
$$;

CREATE OR REPLACE FUNCTION consume_referral_bulk_credit(p_user_id text)
RETURNS boolean
LANGUAGE plpgsql
AS $$
DECLARE
  v_balance integer;
BEGIN
  PERFORM 1 FROM users WHERE id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF (SELECT is_pro FROM users WHERE id=p_user_id) THEN RETURN true; END IF;

  SELECT COALESCE(sum(amount), 0)::integer
  INTO v_balance
  FROM referral_credit_ledger
  WHERE user_id = p_user_id;

  IF v_balance <= 0 THEN
    RETURN false;
  END IF;

  INSERT INTO referral_credit_ledger (user_id, amount, reason)
  VALUES (p_user_id, -1, 'referral_bulk_scan');
  RETURN true;
END;
$$;

-- Durable authorization: a session's charge and its decision commit together.
CREATE TABLE IF NOT EXISTS bulk_scan_authorizations (
  session_hash text PRIMARY KEY,
  user_id text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  allowed boolean NOT NULL,
  expires_at timestamptz NOT NULL
);
ALTER TABLE bulk_scan_authorizations ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION authorize_bulk_scan(
  p_user_id text, p_session_hash text, p_free_limit int, p_expires_at timestamptz
) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_allowed boolean; v_owner text; v_result jsonb;
BEGIN
  PERFORM 1 FROM users WHERE id = p_user_id FOR UPDATE;
  IF NOT FOUND OR p_expires_at <= now() THEN RETURN false; END IF;
  SELECT allowed, user_id INTO v_allowed, v_owner
    FROM bulk_scan_authorizations WHERE session_hash = p_session_hash;
  IF FOUND THEN RETURN v_owner = p_user_id AND v_allowed; END IF;
  v_result := CASE WHEN p_free_limit = 2147483647 THEN '{"allowed":true}'::jsonb
    ELSE consume_feature_usage(p_user_id, 'bulk_scan', 'lifetime', p_free_limit) END;
  v_allowed := COALESCE((v_result->>'allowed')::boolean, false);
  IF NOT v_allowed THEN v_allowed := consume_referral_bulk_credit(p_user_id); END IF;
  DELETE FROM bulk_scan_authorizations WHERE expires_at < now();
  INSERT INTO bulk_scan_authorizations VALUES(p_session_hash, p_user_id, v_allowed, p_expires_at);
  RETURN v_allowed;
END;
$$;

-- Separate payment sources so one provider cannot revoke another's paid access.
CREATE TABLE IF NOT EXISTS subscription_entitlements (
  user_id text NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  provider text NOT NULL,
  active boolean NOT NULL,
  version_ms bigint NOT NULL,
  event_id text NOT NULL,
  PRIMARY KEY(user_id, provider)
);
ALTER TABLE subscription_entitlements ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION apply_subscription_entitlement(
  p_user_id text, p_provider text, p_active boolean, p_version_ms bigint, p_event_id text
) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_changed int;
BEGIN
  IF EXISTS (SELECT 1 FROM account_deletion_requests
    WHERE user_hash=encode(sha256(convert_to(p_user_id,'UTF8')),'hex') AND expires_at > now()) THEN RETURN false; END IF;
  INSERT INTO users(id) VALUES(p_user_id) ON CONFLICT DO NOTHING;
  PERFORM 1 FROM users WHERE id = p_user_id FOR UPDATE;
  INSERT INTO subscription_entitlements VALUES(p_user_id, p_provider, p_active, p_version_ms, p_event_id)
  ON CONFLICT(user_id, provider) DO UPDATE SET
    active=EXCLUDED.active, version_ms=EXCLUDED.version_ms, event_id=EXCLUDED.event_id
  WHERE subscription_entitlements.version_ms < EXCLUDED.version_ms;
  GET DIAGNOSTICS v_changed = ROW_COUNT;
  IF v_changed > 0 THEN
    UPDATE users SET is_pro = EXISTS(
      SELECT 1 FROM subscription_entitlements WHERE user_id=p_user_id AND active
    ) WHERE id=p_user_id;
  END IF;
  RETURN v_changed > 0;
END;
$$;

-- Minimal security receipts survive deletion for 90 days; no email, name, or photo.
CREATE TABLE IF NOT EXISTS deleted_installations (
  installation_hash text PRIMARY KEY,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '90 days'
);
CREATE TABLE IF NOT EXISTS account_deletion_requests (
  user_hash text PRIMARY KEY,
  completed boolean NOT NULL DEFAULT false,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '90 days'
);
ALTER TABLE deleted_installations ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_deletion_requests ENABLE ROW LEVEL SECURITY;

-- Check an existing subscriber and consume exactly one request in the same
-- transaction. A denied request leaves both scan credits and rate budgets alone.
CREATE OR REPLACE FUNCTION public.authorize_pro_request(p_user_id text, p_scope text)
RETURNS text
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_active boolean;
  v_key text;
  v_limit integer;
  v_now timestamptz := statement_timestamp();
BEGIN
  CASE p_scope
    WHEN 'history' THEN v_key := 'history-requests:'; v_limit := 6;
    WHEN 'regions' THEN v_key := 'scan-requests:regions:'; v_limit := 600;
    WHEN 'primary' THEN v_key := 'scan-requests:primary:'; v_limit := 120;
    ELSE RAISE EXCEPTION 'Invalid request scope';
  END CASE;
  SELECT is_pro INTO v_active FROM public.users WHERE id = p_user_id FOR SHARE;
  IF EXISTS (SELECT 1 FROM public.account_deletion_requests
             WHERE user_hash = encode(sha256(convert_to(p_user_id, 'UTF8')), 'hex')
               AND expires_at > v_now) THEN
    RETURN 'deleting';
  END IF;
  IF v_active IS NOT TRUE THEN RETURN 'inactive'; END IF;
  IF public.consume_service_rate_limit(v_key || p_user_id, v_limit, v_now, 60) THEN
    RETURN 'allowed';
  END IF;
  RETURN 'limited';
END;
$$;

REVOKE EXECUTE ON FUNCTION public.authorize_pro_request(text, text) FROM PUBLIC;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    REVOKE EXECUTE ON FUNCTION public.authorize_pro_request(text, text) FROM anon;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    REVOKE EXECUTE ON FUNCTION public.authorize_pro_request(text, text) FROM authenticated;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN
    GRANT EXECUTE ON FUNCTION public.authorize_pro_request(text, text) TO service_role;
  END IF;
END $$;

CREATE OR REPLACE FUNCTION stage_account_deletion(p_user_id text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO account_deletion_requests(user_hash)
  VALUES(encode(sha256(convert_to(p_user_id,'UTF8')),'hex')) ON CONFLICT DO NOTHING;
  INSERT INTO deleted_installations(installation_hash)
  SELECT installation_hash FROM referral_attributions
  WHERE referred_user_id=p_user_id AND installation_hash IS NOT NULL
  ON CONFLICT(installation_hash) DO UPDATE SET expires_at=now()+interval '90 days';
  DELETE FROM notification_devices WHERE app_user_id=p_user_id OR clerk_user_id=p_user_id;
  DELETE FROM users WHERE id=p_user_id;
  DELETE FROM deleted_installations WHERE expires_at < now();
  DELETE FROM account_deletion_requests WHERE expires_at < now();
END;
$$;

CREATE OR REPLACE FUNCTION purge_expired_reliability_state()
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM deleted_installations WHERE expires_at < now();
  DELETE FROM account_deletion_requests WHERE expires_at < now();
  DELETE FROM bulk_scan_authorizations WHERE expires_at < now();
END;
$$;

-- Supabase includes pg_cron. Plain local PostgreSQL tests may not have it installed.
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_available_extensions WHERE name='pg_cron') THEN
    CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
    PERFORM cron.schedule('brickval-reliability-cleanup', '15 3 * * *',
      'SELECT public.purge_expired_reliability_state();');
  END IF;
END $$;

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
