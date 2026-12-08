-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/02_test_procedures.sql
-- Purpose    : Test the 4 procedures (IN, OUT and IN OUT parameters) with
--              normal, edge-case and invalid inputs on the real data. The
--              whole test runs in one transaction that is ROLLED BACK at the
--              end, so the 157,793 prices are left unchanged.
-- Run as     : sqlplus /nolog @tests/02_test_procedures.sql
--              (run before the Phase VI triggers, or on a weekend: the
--              triggers correctly block DML on weekdays)
-- Output     : screenshots/p5_03_test_procedures_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220 PAGESIZE 100 FEEDBACK OFF
SPOOL screenshots/p5_03_test_procedures_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

DECLARE
  v_pass      PLS_INTEGER := 0;
  v_fail      PLS_INTEGER := 0;
  v_txt       VARCHAR2(4000);
  v_counter   PLS_INTEGER := 0;
  v_obs_id    price_observation.observation_id%TYPE;
  v_first_id  price_observation.observation_id%TYPE;
  v_mode      VARCHAR2(20);
  v_prev_rwf  price_observation.price_rwf%TYPE;
  v_price     price_observation.price_rwf%TYPE;
  v_created   PLS_INTEGER;
  v_created2  PLS_INTEGER;
  v_msg       VARCHAR2(4000);
  v_alert_id  price_alert.alert_id%TYPE;
  v_status    price_alert.status%TYPE;
  v_closed    price_alert.closed_at%TYPE;
  v_expected  PLS_INTEGER;
  v_obs_start PLS_INTEGER;
  v_alr_start PLS_INTEGER;

  PROCEDURE report(p_id VARCHAR2, p_case VARCHAR2, p_type VARCHAR2,
                   p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE) OR (p_expected IS NULL AND p_actual IS NULL);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_case, 62) ||
                         RPAD(NVL(p_expected, 'NULL'), 20) || RPAD(NVL(p_actual, 'NULL'), 20) ||
                         CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;
BEGIN
  SELECT COUNT(*) INTO v_obs_start FROM price_observation;
  SELECT COUNT(*) INTO v_alr_start FROM price_alert;

  DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('TYPE', 9) || RPAD('TEST CASE', 62) ||
                       RPAD('EXPECTED', 20) || RPAD('ACTUAL', 20) || 'RESULT');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 120, '-'));

  -- ================= sp_record_price (IN, OUT, IN OUT) =================
  -- Mugera Maize Retail: Aug 2026 = 500 RWF. Record Sep 2026 = 650 (+30 %).
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_obs_id, v_mode);
  v_first_id := v_obs_id;
  report('P01', 'sp_record_price new month (Sep 2026, 650) -> mode', 'NORMAL', 'INSERTED', v_mode);
  report('P02', '... IN OUT counter 0 -> 1', 'NORMAL', '1', TO_CHAR(v_counter));
  report('P03', '... OUT observation_id continues after 157793', 'NORMAL', 'TRUE',
         CASE WHEN v_obs_id > 157793 THEN 'TRUE' ELSE 'FALSE (' || v_obs_id || ')' END);

  sp_record_price(2374, 51, 1, DATE '2026-09-17', 640, v_counter, v_obs_id, v_mode);
  report('P04', 'sp_record_price same month, date 17 Sep -> mode', 'EDGE', 'UPDATED', v_mode);
  report('P05', '... normalised to 1 Sep: same observation_id', 'EDGE', TO_CHAR(v_first_id), TO_CHAR(v_obs_id));

  BEGIN sp_record_price(2374, 51, 1, DATE '2026-10-01', 0, v_counter, v_obs_id, v_mode); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P06', 'sp_record_price price 0', 'INVALID', '-20012', v_txt);
  report('P07', '... counter unchanged after the failure', 'INVALID', '2', TO_CHAR(v_counter));

  BEGIN sp_record_price(999999, 51, 1, DATE '2026-10-01', 500, v_counter, v_obs_id, v_mode); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P08', 'sp_record_price unknown market 999999', 'INVALID', '-20013', v_txt);

  DECLARE v_null PLS_INTEGER; BEGIN
    sp_record_price(2374, 51, 1, DATE '2026-10-01', 500, v_null, v_obs_id, v_mode); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P09', 'sp_record_price NULL IN OUT counter', 'INVALID', '-20021', v_txt);

  -- ================= sp_correct_observation (IN, IN OUT) =================
  sp_correct_observation(v_first_id, 600, v_prev_rwf);
  SELECT price_rwf INTO v_price FROM price_observation WHERE observation_id = v_first_id;
  report('P10', 'sp_correct_observation 640 -> 600: IN OUT previous price', 'NORMAL', '640', TO_CHAR(v_prev_rwf));
  report('P11', '... new price stored', 'NORMAL', '600', TO_CHAR(v_price));

  BEGIN sp_correct_observation(-1, 600, v_prev_rwf); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P12', 'sp_correct_observation unknown observation -1', 'INVALID', '-20032', v_txt);

  BEGIN sp_correct_observation(v_first_id, -5, v_prev_rwf); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P13', 'sp_correct_observation negative price -5', 'INVALID', '-20031', v_txt);

  -- ================= sp_generate_alerts_bulk (cursor + BULK COLLECT + FORALL) =================
  -- Independent check: count July 2026 spikes with plain SQL, then compare.
  SELECT COUNT(*) INTO v_expected
  FROM  (SELECT o.obs_month, o.commodity_id, o.price_rwf,
                LAG(o.price_rwf) OVER (PARTITION BY o.market_id, o.commodity_id, o.price_type_id
                                       ORDER BY o.obs_month) AS prev
         FROM   price_observation o WHERE o.obs_month <= DATE '2026-07-01') x
  JOIN   price_threshold t ON t.commodity_id = x.commodity_id
  WHERE  x.obs_month = DATE '2026-07-01' AND x.prev > 0
  AND    (x.price_rwf - x.prev) / x.prev * 100 > t.max_increase_pct;

  v_created := 0;
  sp_generate_alerts_bulk(DATE '2026-07-01', 500, v_created, v_msg);
  report('P14', 'sp_generate_alerts_bulk Jul 2026 = SQL count of spikes', 'NORMAL', TO_CHAR(v_expected), TO_CHAR(v_created));

  v_created2 := 0;
  sp_generate_alerts_bulk(DATE '2026-07-01', 500, v_created2, v_msg);
  report('P15', '... run again for Jul 2026: no duplicate alerts', 'EDGE', '0', TO_CHAR(v_created2));

  -- Sep 2026 = 600 vs Aug 500 = +20 %, NOT above Maize's 20 % threshold
  v_created2 := 0;
  sp_generate_alerts_bulk(DATE '2026-09-01', 1, v_created2, v_msg);
  report('P16', 'Sep 2026 Maize +20 % exactly = threshold -> no alert (LIMIT 1)', 'EDGE', '0', TO_CHAR(v_created2));

  sp_correct_observation(v_first_id, 650, v_prev_rwf);   -- now +30 %
  v_created2 := 0;
  sp_generate_alerts_bulk(DATE '2026-09-01', 1, v_created2, v_msg);
  report('P17', 'Sep 2026 Maize +30 % > 20 % -> 1 alert', 'NORMAL', '1', TO_CHAR(v_created2));

  BEGIN v_created2 := 0; sp_generate_alerts_bulk(NULL, 500, v_created2, v_msg); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P18', 'sp_generate_alerts_bulk NULL month', 'INVALID', '-20050', v_txt);

  -- ================= sp_resolve_alert (IN, OUT) =================
  SELECT alert_id INTO v_alert_id FROM price_alert WHERE observation_id = v_first_id;

  sp_resolve_alert(v_alert_id, 'FOOD_ANALYST', NULL, 'CONFIRMED', v_msg);
  SELECT status INTO v_status FROM price_alert WHERE alert_id = v_alert_id;
  report('P19', 'sp_resolve_alert OPEN -> CONFIRMED', 'NORMAL', 'CONFIRMED', v_status);

  sp_resolve_alert(v_alert_id, 'DISTRICT_OFFICER', 'Informed cooperatives; stock release requested', 'CLOSED', v_msg);
  SELECT status, closed_at INTO v_status, v_closed FROM price_alert WHERE alert_id = v_alert_id;
  report('P20', 'sp_resolve_alert CONFIRMED -> CLOSED (closed_at set)', 'NORMAL', 'CLOSED',
         v_status || CASE WHEN v_closed IS NULL THEN ' (no closed_at)' END);
  report('P21', '... OUT summary message', 'NORMAL', 'Alert ' || v_alert_id || ' moved from CONFIRMED to CLOSED.', v_msg);

  BEGIN sp_resolve_alert(v_alert_id, NULL, NULL, 'CONFIRMED', v_msg); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P22', 'sp_resolve_alert CLOSED -> CONFIRMED (not allowed)', 'EDGE', '-20043', v_txt);

  BEGIN sp_resolve_alert(v_alert_id, NULL, NULL, 'REVIEWED', v_msg); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P23', 'sp_resolve_alert unknown status REVIEWED', 'INVALID', '-20041', v_txt);

  BEGIN sp_resolve_alert(v_alert_id, NULL, '  ', 'CLOSED', v_msg); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P24', 'sp_resolve_alert CLOSED without action_taken', 'INVALID', '-20040', v_txt);

  BEGIN sp_resolve_alert(-1, NULL, NULL, 'CONFIRMED', v_msg); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('P25', 'sp_resolve_alert unknown alert -1', 'INVALID', '-20042', v_txt);

  -- ================= Undo everything =================
  ROLLBACK;
  SELECT COUNT(*) INTO v_counter FROM price_observation;
  report('P26', 'after ROLLBACK: price_observation count unchanged', 'NORMAL', TO_CHAR(v_obs_start), TO_CHAR(v_counter));
  SELECT COUNT(*) INTO v_counter FROM price_alert;
  report('P27', 'after ROLLBACK: price_alert count unchanged', 'NORMAL', TO_CHAR(v_alr_start), TO_CHAR(v_counter));

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 120, '-'));
  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || (v_pass + v_fail) || ' tests, ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('TEST RUN STOPPED: ' || SQLERRM);
END;
/

SPOOL OFF
EXIT
