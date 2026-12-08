-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/03_audit_log_queries.sql  (Phase VI - audit log queries)
-- Purpose    : Read the two audit tables:
--                OPERATION_AUDIT_LOG - every DML attempt, ALLOWED or DENIED
--                AUDIT_LOG           - old/new values of every KEPT price change
--                                      (written by the compound trigger)
-- Run as     : sqlplus /nolog @queries/03_audit_log_queries.sql
-- Output     : screenshots/p6_03_audit_queries_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET LINESIZE 230 PAGESIZE 100 FEEDBACK ON
SPOOL screenshots/p6_03_audit_queries_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

COLUMN table_name FORMAT A18
COLUMN operation  FORMAT A9
COLUMN result     FORMAT A7
COLUMN day        FORMAT A10

PROMPT ===== 1. Denied attempts per user per day (security monitoring)
SELECT TO_CHAR(action_date, 'YYYY-MM-DD') AS day, username, COUNT(*) AS denied_attempts
FROM   operation_audit_log
WHERE  result = 'DENIED'
GROUP  BY TO_CHAR(action_date, 'YYYY-MM-DD'), username
ORDER  BY day DESC, denied_attempts DESC;

PROMPT ===== 2. Attempts per table, operation and result
SELECT table_name, operation, result, COUNT(*) AS attempts
FROM   operation_audit_log
GROUP  BY table_name, operation, result
ORDER  BY table_name, operation, result;

PROMPT ===== 3. Every DENIED attempt, newest first (who, when, which table, why)
COLUMN action_at FORMAT A19
COLUMN message   FORMAT A110
SELECT audit_id, username, TO_CHAR(action_date, 'YYYY-MM-DD HH24:MI:SS') AS action_at,
       table_name, operation, result, message
FROM   operation_audit_log
WHERE  result = 'DENIED'
ORDER  BY audit_id DESC;

PROMPT ===== 4. Users who were denied more than once on the same day (possible misuse)
SELECT username, TO_CHAR(action_date, 'YYYY-MM-DD') AS day, COUNT(*) AS denied
FROM   operation_audit_log
WHERE  result = 'DENIED'
GROUP  BY username, TO_CHAR(action_date, 'YYYY-MM-DD')
HAVING COUNT(*) > 1
ORDER  BY denied DESC;

PROMPT ===== 5. Price change history kept by the compound trigger (AUDIT_LOG)
COLUMN record_id  FORMAT A10
COLUMN action     FORMAT A7
COLUMN db_user    FORMAT A12
COLUMN old_values FORMAT A62
COLUMN new_values FORMAT A62
SELECT audit_id, record_id, action, db_user,
       TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_at, old_values, new_values
FROM   audit_log
WHERE  table_name = 'PRICE_OBSERVATION'
ORDER  BY audit_id DESC
FETCH FIRST 10 ROWS ONLY;

SPOOL OFF
EXIT
