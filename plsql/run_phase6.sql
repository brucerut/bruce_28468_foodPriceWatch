-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/run_phase6.sql  (Phase VI - build the rule, triggers and security)
-- Purpose    : Create, in order, in c_28468_bruce_pricewatch_db:
--                01 HOLIDAYS + OPERATION_AUDIT_LOG
--                02 rule clock, vw_upcoming_month_holidays, fn_rule_reason,
--                   fn_is_operation_allowed, sp_log_attempt
--                03 12 simple statement-level triggers
--                04 compound trigger on PRICE_OBSERVATION
--                05 injection-safe search function
--                06 roles and test users (access control)
--              then prove every object is VALID and every trigger ENABLED.
-- Run as     : sqlplus /nolog @plsql/run_phase6.sql
--              (asks for the bruce_admin password and the test users' password)
-- Output     : screenshots/p6_01_build_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO OFF FEEDBACK ON
SET LINESIZE 200 PAGESIZE 100
SPOOL screenshots/p6_01_build_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

PROMPT ===== 01 tables
@plsql/triggers/01_holidays_and_audit_tables.sql
PROMPT ===== 02 rule function and logger
@plsql/triggers/02_rule_function_and_logger.sql
SHOW ERRORS
PROMPT ===== 03 simple triggers
@plsql/triggers/03_simple_triggers.sql
SHOW ERRORS
PROMPT ===== 04 compound trigger
@plsql/triggers/04_compound_trigger.sql
SHOW ERRORS
PROMPT ===== 05 safe search
@plsql/triggers/05_safe_search.sql
SHOW ERRORS
PROMPT ===== 06 access control
@plsql/triggers/06_access_control.sql

PROMPT ===== Proof: Phase VI objects are VALID
COLUMN object_name FORMAT A34
COLUMN object_type FORMAT A13
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PKG_RULE_CLOCK', 'FN_RULE_REASON', 'FN_IS_OPERATION_ALLOWED', 'VW_UPCOMING_MONTH_HOLIDAYS',
                       'SP_LOG_ATTEMPT', 'FN_SEARCH_MARKET_PRICES', 'HOLIDAYS', 'OPERATION_AUDIT_LOG')
   OR  object_type = 'TRIGGER'
ORDER  BY object_type, object_name;

PROMPT ===== Proof: every trigger is ENABLED, and which table it protects
COLUMN trigger_name FORMAT A34
COLUMN trigger_type FORMAT A16
COLUMN table_name   FORMAT A18
SELECT trigger_name, trigger_type, table_name, status FROM user_triggers ORDER BY table_name;

PROMPT ===== Proof: USER_ERRORS is empty
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

SPOOL OFF
EXIT
