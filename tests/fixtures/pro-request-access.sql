-- Run only on the disposable database created by test-reliability-database.py.
BEGIN;
DO $$
DECLARE
  scope text;
  budget_key text;
  max_calls integer;
BEGIN
  IF authorize_pro_request('request-test','primary') IS DISTINCT FROM 'inactive' THEN
    RAISE EXCEPTION 'A missing user must be denied';
  END IF;
  INSERT INTO users(id) VALUES ('request-test');
  IF authorize_pro_request('request-test','primary') IS DISTINCT FROM 'inactive' OR
     EXISTS(SELECT 1 FROM service_rate_limits WHERE key LIKE '%:request-test') THEN
    RAISE EXCEPTION 'An inactive account consumed budget';
  END IF;
  UPDATE users SET is_pro=true WHERE id='request-test';
  FOR scope, budget_key, max_calls IN VALUES
    ('primary', 'scan-requests:primary:request-test', 120),
    ('regions', 'scan-requests:regions:request-test', 600),
    ('history', 'history-requests:request-test', 6)
  LOOP
    INSERT INTO service_rate_limits(key,window_start,used)
    VALUES(budget_key,now(),max_calls-1);
    IF authorize_pro_request('request-test',scope) IS DISTINCT FROM 'allowed' THEN
      RAISE EXCEPTION 'Final request denied for %',scope;
    END IF;
    IF authorize_pro_request('request-test',scope) IS DISTINCT FROM 'limited'
       OR (SELECT used FROM service_rate_limits WHERE key=budget_key) IS DISTINCT FROM max_calls THEN
      RAISE EXCEPTION 'Exceeded budget for %',scope;
    END IF;
    UPDATE service_rate_limits SET window_start=now()-interval '61 seconds' WHERE key=budget_key;
    IF authorize_pro_request('request-test',scope) IS DISTINCT FROM 'allowed' THEN
      RAISE EXCEPTION 'Expired window still blocking %',scope;
    END IF;
    IF (SELECT used FROM service_rate_limits WHERE key=budget_key) IS DISTINCT FROM 1 THEN
      RAISE EXCEPTION 'Window failed to reset for %',scope;
    END IF;
  END LOOP;
  INSERT INTO account_deletion_requests(user_hash)
    VALUES(encode(sha256(convert_to('request-test','UTF8')),'hex'));
  IF authorize_pro_request('request-test','primary') IS DISTINCT FROM 'deleting' THEN
    RAISE EXCEPTION 'Active deletion receipt must take priority';
  END IF;
  IF (SELECT used FROM service_rate_limits WHERE key='scan-requests:primary:request-test') IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'A pending deletion consumed budget';
  END IF;
END;
$$;
ROLLBACK;
