-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/01_test_functions.sql
-- Purpose    : Test the 4 functions with normal, edge-case and invalid inputs.
--              Every test compares an EXPECTED value (taken from the real
--              data) with the ACTUAL result and prints PASS or FAIL.
-- Run as     : sqlplus /nolog @tests/01_test_functions.sql
-- Output     : screenshots/p5_02_test_functions_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220 PAGESIZE 100 FEEDBACK OFF
SPOOL screenshots/p5_02_test_functions_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

DECLARE
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;
  v_num  NUMBER;
  v_txt  VARCHAR2(100);

  -- Prints one result row and counts it.
  PROCEDURE report(p_id VARCHAR2, p_case VARCHAR2, p_type VARCHAR2,
                   p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := (p_expected = p_actual) OR (p_expected IS NULL AND p_actual IS NULL);
  BEGIN
    v_ok := NVL(v_ok, FALSE);
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_case, 64) ||
                         RPAD(NVL(p_expected, 'NULL'), 10) ||
                         RPAD(NVL(p_actual, 'NULL'), 10) ||
                         CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('TYPE', 9) || RPAD('TEST CASE', 64) ||
                       RPAD('EXPECTED', 10) || RPAD('ACTUAL', 10) || 'RESULT');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 102, '-'));

  -- ---------------- fn_get_threshold_pct (lookup) ----------------
  report('F01', 'fn_get_threshold_pct(51 Maize, staple)', 'NORMAL', '20', TO_CHAR(fn_get_threshold_pct(51)));
  report('F02', 'fn_get_threshold_pct(68 Cassava, non-staple)', 'NORMAL', '25', TO_CHAR(fn_get_threshold_pct(68)));

  -- Edge: commodity exists but has no threshold row -> default 25
  SAVEPOINT f03;
  INSERT INTO commodity (commodity_id, commodity_name, category_id, unit_id) VALUES (99999, 'Test millet', 1, 1);
  report('F03', 'fn_get_threshold_pct(new commodity, no threshold row)', 'EDGE', '25', TO_CHAR(fn_get_threshold_pct(99999)));
  ROLLBACK TO f03;

  BEGIN v_num := fn_get_threshold_pct(NULL); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F04', 'fn_get_threshold_pct(NULL)', 'INVALID', '-20001', v_txt);

  BEGIN v_num := fn_get_threshold_pct(-999999); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F05', 'fn_get_threshold_pct(-999999 unknown commodity)', 'INVALID', '-20002', v_txt);

  -- ---------------- fn_price_usd (calculation) ----------------
  report('F06', 'fn_price_usd(433.33 RWF, Jan 2025; rate 1,373.63)', 'NORMAL', '.3155', TO_CHAR(fn_price_usd(433.33, DATE '2025-01-01')));
  report('F07', 'fn_price_usd(0 RWF, Jan 2025)', 'EDGE', '0', TO_CHAR(fn_price_usd(0, DATE '2025-01-01')));
  report('F08', 'fn_price_usd(1470.59, Dec 2026: no rate yet -> Aug 2026 rate)', 'EDGE', '1', TO_CHAR(fn_price_usd(1470.59, DATE '2026-12-01')));

  BEGIN v_num := fn_price_usd(-10, DATE '2025-01-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F09', 'fn_price_usd(-10 RWF)', 'INVALID', '-20005', v_txt);

  BEGIN v_num := fn_price_usd(100, DATE '1999-01-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F10', 'fn_price_usd(100, Jan 1999 = before any rate)', 'INVALID', '-20006', v_txt);

  BEGIN v_num := fn_price_usd(NULL, DATE '2025-01-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F11', 'fn_price_usd(NULL price)', 'INVALID', '-20004', v_txt);

  -- ---------------- fn_pct_change (calculation) ----------------
  report('F12', 'fn_pct_change(Mugera Maize Retail Nov 2024: 437.25->586.46)', 'NORMAL', '34.12',
         TO_CHAR(fn_pct_change(2374, 51, 1, DATE '2024-11-01')));
  report('F13', 'fn_pct_change(... Dec 2024: 586.46->571.25, a fall)', 'NORMAL', '-2.59',
         TO_CHAR(fn_pct_change(2374, 51, 1, DATE '2024-12-01')));
  report('F14', 'fn_pct_change(... Oct 2016 = first price, no history)', 'EDGE', NULL,
         TO_CHAR(fn_pct_change(2374, 51, 1, DATE '2016-10-01')));

  BEGIN v_num := fn_pct_change(2374, 51, 1, DATE '1999-01-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F15', 'fn_pct_change(month with no price)', 'INVALID', '-20009', v_txt);

  BEGIN v_num := fn_pct_change(NULL, 51, 1, DATE '2024-11-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F16', 'fn_pct_change(NULL market)', 'INVALID', '-20008', v_txt);

  -- ---------------- fn_validate_observation (validation) ----------------
  report('F17', 'fn_validate_observation(Mugera, Maize, Retail, Sep 2026, 450)', 'NORMAL', 'VALID',
         fn_validate_observation(2374, 51, 1, DATE '2026-09-01', 450));
  report('F18', 'fn_validate_observation(price 0.01 = smallest valid)', 'EDGE', 'VALID',
         fn_validate_observation(2374, 51, 1, DATE '2026-09-01', 0.01));

  BEGIN v_txt := fn_validate_observation(2374, 51, 1, DATE '2026-09-01', 0);
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F19', 'fn_validate_observation(price 0 = boundary, rejected)', 'EDGE', '-20012', v_txt);

  BEGIN v_txt := fn_validate_observation(2374, 51, 1, DATE '2026-09-01', -500);
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F20', 'fn_validate_observation(price -500)', 'INVALID', '-20012', v_txt);

  BEGIN v_txt := fn_validate_observation(999999, 51, 1, DATE '2026-09-01', 450);
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F21', 'fn_validate_observation(unknown market 999999)', 'INVALID', '-20013', v_txt);

  BEGIN v_txt := fn_validate_observation(2374, 51, 1, NULL, 450);
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('F22', 'fn_validate_observation(NULL month)', 'INVALID', '-20011', v_txt);

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 102, '-'));
  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || (v_pass + v_fail) || ' tests, ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

-- One friendly message in full, as a user would see it
BEGIN
  DBMS_OUTPUT.PUT_LINE(fn_validate_observation(2374, 51, 1, DATE '2026-09-01', -500));
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Message shown to the user: ' || SQLERRM);
END;
/

SPOOL OFF
EXIT
