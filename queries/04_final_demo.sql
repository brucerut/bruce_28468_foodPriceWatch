-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/04_final_demo.sql  (Phase VII - Task 6, live demonstration)
-- Purpose    : The live demo steps 2-4 of the brief, in order, in one script:
--                2. connect to the PDB and show its name
--                3. run one function and one procedure, and show the result
--                   in the table (on a weekday the rule would block the
--                   procedure, so the owner-only test date is set to a
--                   Saturday for this session; the change is rolled back at
--                   the end so the demo leaves the data unchanged)
--                4. trigger a denied action and show it in the audit log
-- Run as     : sqlplus /nolog @queries/04_final_demo.sql
--              (asks for the bruce_admin password; it is not stored here)
-- =============================================================================
SET VERIFY OFF
ACCEPT admin_pw CHAR PROMPT 'Password for bruce_admin: ' HIDE
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
SET LINESIZE 200 PAGESIZE 100 FEEDBACK OFF
COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
COLUMN message  FORMAT A70 WORD_WRAPPED
COLUMN market_name    FORMAT A12
COLUMN commodity_name FORMAT A12
COLUMN table_name     FORMAT A18

PROMPT
PROMPT ===== Step 2. Connected to my PDB
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'Dy DD Mon YYYY HH24:MI', 'NLS_DATE_LANGUAGE=ENGLISH') AS now
FROM   dual;

PROMPT
PROMPT ===== Step 3a. Function: maize (51) in Mugera market (2374), August 2026
SELECT fn_pct_change(2374, 51, 1, DATE '2026-08-01')  AS pct_change_vs_july,
       fn_price_usd(650, DATE '2026-08-01')           AS usd_for_650_rwf
FROM   dual;

PROMPT
PROMPT ===== Step 3b. Procedure: record the September 2026 maize price (650 RWF)
VARIABLE v_id NUMBER
DECLARE
  v_counter PLS_INTEGER := 0;
  v_mode    VARCHAR2(20);
BEGIN
  pkg_rule_clock.set_test_date(DATE '2026-12-12');   -- Saturday, this session only
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, :v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('sp_record_price: observation ' || :v_id || ' (' || v_mode || ')');
END;
/
PROMPT The new row, read back from the table:
SELECT observation_id, obs_month, market_name, commodity_name, price_rwf, price_usd
FROM   vw_price_report
WHERE  observation_id = :v_id;
ROLLBACK;
EXEC pkg_rule_clock.clear_test_date
PROMPT (rolled back and test date cleared: the demo leaves the prices unchanged)

PROMPT
PROMPT ===== Step 4. Denied action: the same INSERT with the real date
DECLARE
  v_counter PLS_INTEGER := 0;
  v_id      NUMBER;
  v_mode    VARCHAR2(20);
BEGIN
  -- On a weekend the rule allows the change, so the demo checks it against next Monday instead
  IF TO_CHAR(SYSDATE, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN') THEN
    pkg_rule_clock.set_test_date(TRUNC(SYSDATE, 'IW') + 7);
    DBMS_OUTPUT.PUT_LINE('Today is a weekend day, so the rule is checked against next Monday (test date, this session only)');
  END IF;
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('allowed (the rule date is a weekend day that is not a holiday)');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/
ROLLBACK;
EXEC pkg_rule_clock.clear_test_date
PROMPT The attempt, still in the audit log:
SELECT audit_id, username, TO_CHAR(action_date, 'YYYY-MM-DD HH24:MI:SS') AS action_at,
       table_name, operation, result, message
FROM   operation_audit_log
ORDER  BY audit_id DESC
FETCH  FIRST 1 ROWS ONLY;
