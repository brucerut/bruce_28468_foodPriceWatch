-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : innovation/sql/02_live_demo_denied_attempt.sql  (Phase VII - live demo)
-- Purpose    : Live proof that the dashboard reads the real PDB.
--                1. Note "Denied Attempts" on the dashboard's "Alerts and
--                   security" page.
--                2. Run this script on a weekday: the data-entry clerk tries to
--                   record a price, the Phase VI trigger denies it, and the
--                   attempt is written to OPERATION_AUDIT_LOG.
--                3. Press Refresh in Power BI: "Denied Attempts" goes up by 1
--                   and the PW_CLERK row in the audit table changes.
--              Nothing is added to the price data (the change is denied).
-- Run as     : sqlplus /nolog @innovation/sql/02_live_demo_denied_attempt.sql
--              (asks for the pw_clerk password; it is not stored here)
-- =============================================================================
SET VERIFY OFF
ACCEPT user_pw CHAR PROMPT 'Password for pw_clerk / pw_analyst: ' HIDE
CONNECT pw_clerk/&&user_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
DECLARE
  v_counter PLS_INTEGER := 0;
  v_id      NUMBER;
  v_mode    VARCHAR2(20);
BEGIN
  DBMS_OUTPUT.PUT_LINE('user ' || USER || ' in ' || SYS_CONTEXT('USERENV', 'CON_NAME')
                       || ' on ' || TO_CHAR(SYSDATE, 'fmDay DD Mon YYYY HH24:MI', 'NLS_DATE_LANGUAGE=ENGLISH'));
  bruce_admin.sp_record_price(2374, 51, 1, DATE '2026-09-01', 650, v_counter, v_id, v_mode);
  DBMS_OUTPUT.PUT_LINE('recorded (only possible on a weekend that is not a holiday)');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('DENIED: ' || SQLERRM);
END;
/
-- On a weekend the insert is allowed; undo it so the demo never changes the prices
-- (for a weekend demo use step 4 of queries/04_final_demo.sql instead)
ROLLBACK;
