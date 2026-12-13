-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/05_security_demo.sql  (Phase VII - Task 4, security demo)
-- Purpose    : Short live demo of access control and SQL-injection protection,
--              taken from queries/02_phase6_tests.sql (sections 6 and 7).
--              Works on any day and changes no data (nothing is spooled).
--              The weekday/holiday rule and the audit log are shown by
--              queries/04_final_demo.sql.
-- Run as     : sqlplus /nolog @queries/05_security_demo.sql
--              (asks for the bruce_admin and test-user passwords; not stored here)
-- =============================================================================
SET VERIFY OFF FEEDBACK OFF
ACCEPT user_pw CHAR PROMPT 'Password for pw_clerk / pw_analyst: ' HIDE
ACCEPT admin_pw CHAR PROMPT 'Password for bruce_admin: ' HIDE
PROMPT
PROMPT ===== 1. Access control: clerk PW_CLERK cannot touch the tables directly
CONNECT pw_clerk/&&user_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
SHOW USER
-- no privilege on the table -> ORA-00942 (the table is not even visible)
INSERT INTO bruce_admin.price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2026-09-01', 650);
DELETE FROM bruce_admin.price_observation WHERE observation_id = 152725;
-- the clerk cannot move the rule's clock
EXEC bruce_admin.pkg_rule_clock.set_test_date(DATE '2026-12-12')

PROMPT
PROMPT ===== 2. Access control: analyst PW_ANALYST may read but not change
CONNECT pw_analyst/&&user_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
SHOW USER
SELECT COUNT(*) AS prices_analyst_can_read FROM bruce_admin.price_observation;
-- SELECT but no UPDATE -> ORA-01031 insufficient privileges
UPDATE bruce_admin.price_observation SET price_rwf = 1 WHERE observation_id = 152725;

PROMPT
PROMPT ===== 3. SQL injection fails (as PW_ANALYST, through fn_search_market_prices)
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

PROMPT
PROMPT ===== 4. Why: the same input with a bind variable vs glued into the SQL (owner)
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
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
ROLLBACK;
