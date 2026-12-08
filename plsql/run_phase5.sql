-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/run_phase5.sql  (Phase V - compile everything in order)
-- Purpose    : Compile the 4 functions, 4 procedures and the package in
--              c_28468_bruce_pricewatch_db, then prove every object is VALID
--              and USER_ERRORS is empty.
-- Run as     : from the repository root (asks for the bruce_admin password):
--                sqlplus /nolog @plsql/run_phase5.sql
-- Output     : screenshots/p5_01_compile_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 200 PAGESIZE 100
SPOOL screenshots/p5_01_compile_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

PROMPT ===== Functions
@plsql/functions/01_fn_get_threshold_pct.sql
SHOW ERRORS FUNCTION fn_get_threshold_pct
@plsql/functions/02_fn_price_usd.sql
SHOW ERRORS FUNCTION fn_price_usd
@plsql/functions/03_fn_pct_change.sql
SHOW ERRORS FUNCTION fn_pct_change
@plsql/functions/04_fn_validate_observation.sql
SHOW ERRORS FUNCTION fn_validate_observation

PROMPT ===== Procedures
@plsql/procedures/01_sp_record_price.sql
SHOW ERRORS PROCEDURE sp_record_price
@plsql/procedures/02_sp_correct_observation.sql
SHOW ERRORS PROCEDURE sp_correct_observation
@plsql/procedures/03_sp_resolve_alert.sql
SHOW ERRORS PROCEDURE sp_resolve_alert
@plsql/procedures/04_sp_generate_alerts_bulk.sql
SHOW ERRORS PROCEDURE sp_generate_alerts_bulk

PROMPT ===== Package
@plsql/packages/01_pkg_price_watch_spec.sql
SHOW ERRORS PACKAGE pkg_price_watch
@plsql/packages/02_pkg_price_watch_body.sql
SHOW ERRORS PACKAGE BODY pkg_price_watch

PROMPT ===== Proof: every Phase V object is VALID
COLUMN object_name FORMAT A26
COLUMN object_type FORMAT A13
SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS compiled_at
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'SP\_%' ESCAPE '\' OR object_name = 'PKG_PRICE_WATCH')
ORDER  BY object_type, object_name;

PROMPT ===== Proof: USER_ERRORS is empty (must say "no rows selected")
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

SPOOL OFF
EXIT
