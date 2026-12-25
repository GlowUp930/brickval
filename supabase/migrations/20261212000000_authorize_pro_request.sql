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
