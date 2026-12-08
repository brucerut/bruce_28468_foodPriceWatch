-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/04_test_rollback_proof.sql
-- Purpose    : Prove that a transaction which fails part-way leaves the data
--              unchanged:
--                1. a procedure that fails undoes only ITS OWN work (SAVEPOINT
--                   inside the procedure), so the caller decides;
--                2. the caller then ROLLS BACK the whole unit of work
--                   (record price + generate alert), and every count is back
--                   to the baseline.
-- Run as     : sqlplus /nolog @tests/04_test_rollback_proof.sql
-- Output     : screenshots/p5_05_test_rollback_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200 PAGESIZE 100 FEEDBACK OFF
SPOOL screenshots/p5_05_test_rollback_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

VARIABLE obs_before   NUMBER
VARIABLE alert_before NUMBER
VARIABLE total_before NUMBER

-- Baseline
BEGIN
  SELECT COUNT(*), SUM(price_rwf) INTO :obs_before, :total_before FROM price_observation;
  SELECT COUNT(*) INTO :alert_before FROM price_alert;
END;
/
PRINT obs_before
PRINT alert_before

DECLARE
  v_counter PLS_INTEGER := 0;
  v_obs_id  price_observation.observation_id%TYPE;
  v_mode    VARCHAR2(20);
  v_alerts  PLS_INTEGER := 0;
  v_msg     VARCHAR2(4000);
  v_count   PLS_INTEGER;
BEGIN
  -- Step 1: one unit of work = record the September price, then create alerts
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_obs_id, v_mode);
  sp_generate_alerts_bulk(DATE '2026-09-01', 500, v_alerts, v_msg);
  SELECT COUNT(*) INTO v_count FROM price_observation;
  DBMS_OUTPUT.PUT_LINE('Step 1  recorded observation ' || v_obs_id || ' (' || v_mode || '), '
                       || v_alerts || ' alert(s) created; observations now ' || v_count);

  -- Step 2: a second price in the same unit of work fails (price -10)
  BEGIN
    sp_record_price(2374, 51, 1, DATE '2026-10-01', -10, v_counter, v_obs_id, v_mode);
  EXCEPTION
    WHEN OTHERS THEN
      SELECT COUNT(*) INTO v_count FROM price_observation;
      DBMS_OUTPUT.PUT_LINE('Step 2  failed as expected: ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('        the procedure undid only its own work (SAVEPOINT); observations still ' || v_count);
      -- Step 3: the caller decides the whole unit of work must go
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Step 3  caller executed ROLLBACK for the whole unit of work');
  END;
END;
/

-- After: everything is back to the baseline
COLUMN check_name FORMAT A30
SELECT 'price_observation rows' AS check_name, :obs_before AS before,
       (SELECT COUNT(*) FROM price_observation) AS after,
       CASE WHEN :obs_before = (SELECT COUNT(*) FROM price_observation) THEN 'PASS' ELSE 'FAIL' END AS result
FROM dual
UNION ALL
SELECT 'price_alert rows', :alert_before, (SELECT COUNT(*) FROM price_alert),
       CASE WHEN :alert_before = (SELECT COUNT(*) FROM price_alert) THEN 'PASS' ELSE 'FAIL' END
FROM dual
UNION ALL
SELECT 'total of all prices (RWF)', :total_before, (SELECT SUM(price_rwf) FROM price_observation),
       CASE WHEN :total_before = (SELECT SUM(price_rwf) FROM price_observation) THEN 'PASS' ELSE 'FAIL' END
FROM dual;

SPOOL OFF
EXIT
