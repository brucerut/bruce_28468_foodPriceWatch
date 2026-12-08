-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/02_phase6_tests.sql  (Phase VI - all required tests)
-- Purpose    : Every test on the Phase VI checklist, in c_28468_bruce_pricewatch_db:
--                1. the rule function on weekdays, weekends and holidays
--                   (including month and year ends)
--                2. INSERT, UPDATE and DELETE on a weekday are denied (real date)
--                3. INSERT, UPDATE and DELETE on a weekend are allowed
--                4. INSERT on a holiday is denied
--                5. a clear message for a denied action
--                6. a user without privileges is blocked; the app user cannot
--                   bypass the rule, and cannot move the rule's clock
--                7. an SQL injection attempt fails
--                8. every attempt is in the audit log with the user's name
--              Weekend/holiday tests use pkg_rule_clock.set_test_date (owner
--              only, this session only), because today is a weekday.
--              Every data change is rolled back; only the audit rows stay.
-- Run as     : sqlplus /nolog @queries/02_phase6_tests.sql
-- Output     : screenshots/p6_02_tests_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 230 PAGESIZE 100 FEEDBACK OFF
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p6_02_tests_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS Dy', 'NLS_DATE_LANGUAGE=ENGLISH') AS real_now
FROM   dual;

-- Remember where the audit log stood, so section 8 shows only this run
VARIABLE first_audit NUMBER
VARIABLE first_hist  NUMBER
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO :first_audit FROM operation_audit_log;
  SELECT NVL(MAX(audit_id), 0) INTO :first_hist  FROM audit_log;
END;
/

PROMPT
PROMPT ===== 1. The rule function (fn_rule_reason / fn_is_operation_allowed)
COLUMN check_date FORMAT A10
COLUMN day        FORMAT A3
COLUMN expected   FORMAT A8
COLUMN reason     FORMAT A36
COLUMN decision   FORMAT A8
COLUMN result     FORMAT A6
WITH t AS (
  SELECT DATE '2026-12-08' d, 'DENIED'  e, 'today: Tuesday'                         n FROM dual UNION ALL
  SELECT DATE '2026-12-11',   'DENIED',    'Friday'                                   FROM dual UNION ALL
  SELECT DATE '2026-12-12',   'ALLOWED',   'Saturday, no holiday'                     FROM dual UNION ALL
  SELECT DATE '2026-12-13',   'ALLOWED',   'Sunday, no holiday'                       FROM dual UNION ALL
  SELECT DATE '2026-12-25',   'DENIED',    'Christmas, but also a Friday'             FROM dual UNION ALL
  SELECT DATE '2026-12-26',   'DENIED',    'Boxing Day on a Saturday'                 FROM dual UNION ALL
  SELECT DATE '2026-12-31',   'DENIED',    'last day of the year (Thursday)'          FROM dual UNION ALL
  SELECT DATE '2027-01-02',   'DENIED',    'upcoming month: holiday on a Saturday'    FROM dual UNION ALL
  SELECT DATE '2027-01-03',   'ALLOWED',   'upcoming month: normal Sunday'            FROM dual)
SELECT TO_CHAR(d, 'YYYY-MM-DD') AS check_date, TO_CHAR(d, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH') AS day, n AS note,
       fn_rule_reason(d) AS reason, fn_is_operation_allowed(d) AS decision, e AS expected,
       CASE WHEN fn_is_operation_allowed(d) = e THEN 'PASS' ELSE 'FAIL' END AS result
FROM   t ORDER BY d;

PROMPT Holidays of the upcoming month (January 2027, computed from today with ADD_MONTHS):
SELECT * FROM vw_upcoming_month_holidays;

PROMPT
PROMPT ===== 2. Weekday (real date, Tuesday): INSERT, UPDATE and DELETE are DENIED
BEGIN
  pkg_rule_clock.clear_test_date;
  FOR op IN 1 .. 3 LOOP
    BEGIN
      CASE op
        WHEN 1 THEN INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
                    VALUES (2374, 51, 1, DATE '2026-09-01', 650);
        WHEN 2 THEN UPDATE price_observation SET price_rwf = price_rwf + 10 WHERE observation_id = 152725;
        WHEN 3 THEN DELETE FROM price_observation WHERE observation_id = 152725;
      END CASE;
      DBMS_OUTPUT.PUT_LINE('FAIL  ' || CASE op WHEN 1 THEN 'INSERT' WHEN 2 THEN 'UPDATE' ELSE 'DELETE' END || ' was not blocked');
    EXCEPTION WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('PASS  ' || CASE op WHEN 1 THEN 'INSERT' WHEN 2 THEN 'UPDATE' ELSE 'DELETE' END
                           || ' denied -> ' || REGEXP_SUBSTR(SQLERRM, '^[^' || CHR(10) || ']+'));
    END;
  END LOOP;
  -- A simple trigger on another table: MARKET
  BEGIN
    UPDATE market SET market_name = market_name WHERE market_id = 2374;
    DBMS_OUTPUT.PUT_LINE('FAIL  UPDATE market was not blocked');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('PASS  UPDATE on MARKET (simple trigger) denied -> ' || REGEXP_SUBSTR(SQLERRM, '^[^' || CHR(10) || ']+'));
  END;
  ROLLBACK;
END;
/

PROMPT
PROMPT ===== 3. Weekend (rule clock = Saturday 12 Dec 2026): INSERT, UPDATE and DELETE are ALLOWED
DECLARE
  v_counter PLS_INTEGER := 0;
  v_id      price_observation.observation_id%TYPE;
  v_mode    VARCHAR2(20);
  v_rows    PLS_INTEGER;
BEGIN
  pkg_rule_clock.set_test_date(DATE '2026-12-12');
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('PASS  INSERT allowed: observation ' || v_id || ' ' || v_mode);
  UPDATE price_observation SET price_rwf = 660 WHERE observation_id = v_id;
  DBMS_OUTPUT.PUT_LINE('PASS  UPDATE allowed: ' || SQL%ROWCOUNT || ' row');
  DELETE FROM price_observation WHERE observation_id = v_id;
  DBMS_OUTPUT.PUT_LINE('PASS  DELETE allowed: ' || SQL%ROWCOUNT || ' row (its flags go by ON DELETE CASCADE)');
  -- The compound trigger wrote the change history of all three rows to AUDIT_LOG
  SELECT COUNT(*) INTO v_rows FROM audit_log WHERE record_id = TO_CHAR(v_id);
  DBMS_OUTPUT.PUT_LINE('      compound trigger history rows for observation ' || v_id || ': ' || v_rows
                       || ' (INSERT, UPDATE, DELETE)');
  ROLLBACK;
  pkg_rule_clock.clear_test_date;
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('FAIL  weekend DML blocked: ' || SQLERRM);
  ROLLBACK;
  pkg_rule_clock.clear_test_date;
END;
/

PROMPT
PROMPT ===== 4. Holiday (rule clock = Saturday 2 Jan 2027, Day after New Year): INSERT is DENIED
DECLARE
  v_counter PLS_INTEGER := 0;
  v_id      price_observation.observation_id%TYPE;
  v_mode    VARCHAR2(20);
BEGIN
  pkg_rule_clock.set_test_date(DATE '2027-01-02');
  sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('FAIL  holiday INSERT was not blocked');
  ROLLBACK;
  pkg_rule_clock.clear_test_date;
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('PASS  holiday INSERT denied -> ' || REGEXP_SUBSTR(SQLERRM, '^[^' || CHR(10) || ']+'));
  ROLLBACK;
  pkg_rule_clock.clear_test_date;
END;
/

PROMPT
PROMPT ===== 5. The message a user sees (plain SQL, no PL/SQL wrapper)
UPDATE price_observation SET price_rwf = 1 WHERE observation_id = 152725;

PROMPT
PROMPT ===== 6. Access control
PROMPT --- 6a. Clerk (Data Entry Officer) PW_CLERK
CONNECT pw_clerk/&&user_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SHOW USER
-- direct INSERT on the table: no privilege -> ORA-00942 (the table is not even visible)
INSERT INTO bruce_admin.price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2026-09-01', 650);
-- direct DELETE: blocked the same way
DELETE FROM bruce_admin.price_observation WHERE observation_id = 152725;
-- the clerk cannot move the rule's clock to a weekend
EXEC bruce_admin.pkg_rule_clock.set_test_date(DATE '2026-12-12')
-- the allowed path (the procedure) still obeys the weekday rule: the app cannot bypass it
DECLARE
  v_counter PLS_INTEGER := 0;
  v_id      NUMBER;
  v_mode    VARCHAR2(20);
BEGIN
  bruce_admin.sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('FAIL  clerk changed data on a weekday');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('PASS  clerk via sp_record_price on a weekday -> ' || REGEXP_SUBSTR(SQLERRM, '^[^' || CHR(10) || ']+'));
  ROLLBACK;
END;
/

PROMPT --- 6b. Analyst PW_ANALYST (may read, may not change tables)
CONNECT pw_analyst/&&user_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SHOW USER
SELECT COUNT(*) AS prices_analyst_can_read FROM bruce_admin.price_observation;
-- has SELECT but no UPDATE -> ORA-01031 insufficient privileges
UPDATE bruce_admin.price_observation SET price_rwf = 1 WHERE observation_id = 152725;

PROMPT
PROMPT ===== 7. SQL injection (as PW_ANALYST, through fn_search_market_prices)
DECLARE
  v_cur   SYS_REFCURSOR;
  v_month DATE; v_market VARCHAR2(80); v_comm VARCHAR2(80); v_price NUMBER;
  FUNCTION count_rows(p_name VARCHAR2, p_order VARCHAR2 DEFAULT 'OBS_MONTH') RETURN VARCHAR2 IS
    n PLS_INTEGER := 0;
  BEGIN
    v_cur := bruce_admin.fn_search_market_prices(p_name, p_order);
    LOOP FETCH v_cur INTO v_month, v_market, v_comm, v_price; EXIT WHEN v_cur%NOTFOUND; n := n + 1; END LOOP;
    CLOSE v_cur;
    RETURN TO_CHAR(n) || ' rows';
  EXCEPTION WHEN OTHERS THEN RETURN SQLERRM;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('normal search  Mugera                          -> ' || count_rows('Mugera'));
  DBMS_OUTPUT.PUT_LINE('injection      Mugera'' OR ''1''=''1               -> ' || count_rows('Mugera'' OR ''1''=''1'));
  DBMS_OUTPUT.PUT_LINE('injection      sort = PRICE_RWF; DROP TABLE x   -> ' || count_rows('Mugera', 'PRICE_RWF; DROP TABLE x'));
END;
/

PROMPT --- For comparison only (owner, anonymous block): the SAME input glued into the SQL text
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_input VARCHAR2(100) := 'Mugera'' OR ''1''=''1';
  v_bind  NUMBER;
  v_glued NUMBER;
BEGIN
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM price_observation o JOIN market m ON m.market_id = o.market_id
                     WHERE m.market_name = :n' INTO v_bind USING v_input;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM price_observation o JOIN market m ON m.market_id = o.market_id
                     WHERE m.market_name = ''' || v_input || '''' INTO v_glued;
  DBMS_OUTPUT.PUT_LINE('bind variable (safe)        -> ' || v_bind  || ' rows');
  DBMS_OUTPUT.PUT_LINE('concatenated (vulnerable)   -> ' || v_glued || ' rows  <- the injection returned every price');
END;
/

PROMPT
PROMPT ===== 8. Every attempt from this run is in OPERATION_AUDIT_LOG, with the user's name
SET LINESIZE 260
COLUMN audit_id   FORMAT 9999
COLUMN username   FORMAT A11
COLUMN action_at  FORMAT A19
COLUMN rule_date  FORMAT A10
COLUMN table_name FORMAT A17
COLUMN operation  FORMAT A9
COLUMN result     FORMAT A7
COLUMN message    FORMAT A130
SELECT audit_id, username, TO_CHAR(action_date, 'YYYY-MM-DD HH24:MI:SS') AS action_at,
       TO_CHAR(rule_date, 'YYYY-MM-DD') AS rule_date, table_name, operation, result, message
FROM   operation_audit_log
WHERE  audit_id > :first_audit
ORDER  BY audit_id;

SELECT username, result, COUNT(*) AS attempts
FROM   operation_audit_log WHERE audit_id > :first_audit
GROUP  BY username, result ORDER BY username, result;

PROMPT Data changes are rolled back, so the history rows written by the compound trigger in
PROMPT section 3 were rolled back with them (history is kept only for changes that are kept):
SELECT COUNT(*) AS history_rows_kept_from_this_run FROM audit_log WHERE audit_id > :first_hist;
SELECT COUNT(*) AS price_rows_unchanged FROM price_observation;

SPOOL OFF
EXIT
