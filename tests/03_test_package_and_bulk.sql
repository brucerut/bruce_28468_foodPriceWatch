-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/03_test_package_and_bulk.sql
-- Purpose    : Test PKG_PRICE_WATCH: public subprograms give the same results
--              as the standalone objects, the private helper cannot be called
--              from outside, and BULK COLLECT with a tiny LIMIT (many batches)
--              gives the same result as one big batch. Rolled back at the end.
-- Run as     : sqlplus /nolog @tests/03_test_package_and_bulk.sql
-- Output     : screenshots/p5_04_test_package_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220 PAGESIZE 100 FEEDBACK OFF
SPOOL screenshots/p5_04_test_package_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

DECLARE
  v_pass    PLS_INTEGER := 0;
  v_fail    PLS_INTEGER := 0;
  v_txt     VARCHAR2(4000);
  v_big     PLS_INTEGER := 0;
  v_small   PLS_INTEGER := 0;
  v_msg     VARCHAR2(4000);
  v_num     NUMBER;

  PROCEDURE report(p_id VARCHAR2, p_case VARCHAR2, p_type VARCHAR2,
                   p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE) OR (p_expected IS NULL AND p_actual IS NULL);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_case, 66) ||
                         RPAD(NVL(p_expected, 'NULL'), 12) || RPAD(NVL(p_actual, 'NULL'), 12) ||
                         CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('TYPE', 9) || RPAD('TEST CASE', 66) ||
                       RPAD('EXPECTED', 12) || RPAD('ACTUAL', 12) || 'RESULT');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 108, '-'));

  -- Public interface = same answers as the standalone objects
  report('K01', 'pkg.get_threshold_pct(51) = fn_get_threshold_pct(51)', 'NORMAL',
         TO_CHAR(fn_get_threshold_pct(51)), TO_CHAR(pkg_price_watch.get_threshold_pct(51)));
  report('K02', 'pkg.convert_to_usd(433.33, Jan 2025)', 'NORMAL',
         '.3155', TO_CHAR(pkg_price_watch.convert_to_usd(433.33, DATE '2025-01-01')));
  report('K03', 'pkg.calc_mom_pct_change (uses private helper) Nov 2024', 'NORMAL',
         '34.12', TO_CHAR(pkg_price_watch.calc_mom_pct_change(2374, 51, 1, DATE '2024-11-01')));
  report('K04', 'pkg.calc_mom_pct_change first price -> NULL', 'EDGE',
         NULL, TO_CHAR(pkg_price_watch.calc_mom_pct_change(2374, 51, 1, DATE '2016-10-01')));
  report('K05', 'pkg constant c_default_threshold_pct', 'NORMAL',
         '25', TO_CHAR(pkg_price_watch.c_default_threshold_pct));

  BEGIN v_num := pkg_price_watch.calc_mom_pct_change(NULL, 51, 1, DATE '2024-11-01'); v_txt := 'no error';
  EXCEPTION WHEN OTHERS THEN v_txt := TO_CHAR(SQLCODE); END;
  report('K06', 'pkg.calc_mom_pct_change NULL market', 'INVALID', '-20060', v_txt);

  -- Private helper is hidden: calling it from outside does not even compile
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN :x := pkg_price_watch.priv_compute_pct_delta(110, 100); END;' USING OUT v_num;
    v_txt := 'callable';
  EXCEPTION WHEN OTHERS THEN
    v_txt := CASE WHEN SQLERRM LIKE '%PLS-00302%' THEN 'PLS-00302' ELSE SUBSTR(SQLERRM, 1, 12) END;
  END;
  report('K07', 'call private priv_compute_pct_delta from outside', 'INVALID', 'PLS-00302', v_txt);

  -- Bulk: one batch of 500 vs. batches of 2 give the same alerts (Jul 2026)
  SAVEPOINT k08;
  pkg_price_watch.generate_alerts_bulk(DATE '2026-07-01', 500, v_big, v_msg);
  ROLLBACK TO k08;
  pkg_price_watch.generate_alerts_bulk(DATE '2026-07-01', 2, v_small, v_msg);
  report('K08', 'generate_alerts_bulk LIMIT 500 (1 batch) = alerts', 'NORMAL', '29', TO_CHAR(v_big));
  report('K09', 'generate_alerts_bulk LIMIT 2 (15 batches) = same alerts', 'EDGE', TO_CHAR(v_big), TO_CHAR(v_small));
  DBMS_OUTPUT.PUT_LINE('     status message: ' || v_msg);

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 108, '-'));
  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || (v_pass + v_fail) || ' tests, ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

-- Only the 8 public subprograms are visible; priv_compute_pct_delta is not listed
COLUMN procedure_name FORMAT A26
SELECT procedure_name FROM user_procedures
WHERE  object_name = 'PKG_PRICE_WATCH' AND procedure_name IS NOT NULL
ORDER  BY procedure_name;

SPOOL OFF
EXIT
