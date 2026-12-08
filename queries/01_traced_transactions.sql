-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/01_traced_transactions.sql  (Phase VI - Task 5, SQL Trace + TKPROF)
-- Purpose    : Trace two transactions that make the SAME change to the SAME
--              100 prices (observation 157694-157793) in two different ways:
--                TX1 row by row - a PL/SQL loop runs 100 single-row UPDATEs
--                TX2 set based  - one UPDATE statement changes all 100 rows
--              Both run on a simulated Saturday (pkg_rule_clock) so the
--              triggers allow them, and both are ROLLED BACK. TKPROF formats
--              the trace files into trace/.
-- Run as     : sqlplus /nolog @queries/01_traced_transactions.sql
--              (the trace files are on this machine, so TKPROF can read them)
-- Output     : trace/tx1_row_by_row.prf, trace/tx2_set_based.prf,
--              screenshots/p6_04_trace_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON TIMING ON
SPOOL screenshots/p6_04_trace_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

EXEC pkg_rule_clock.set_test_date(DATE '2026-12-12')

-- ---------------------------------------------------------------------------
-- TX1: row by row
-- ---------------------------------------------------------------------------
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'tx1_row_by_row';
COLUMN tracefile NEW_VALUE tx1_file FORMAT A90
SELECT value AS tracefile FROM v$diag_info WHERE name = 'Default Trace File';
ALTER SESSION SET SQL_TRACE = TRUE;

BEGIN
  FOR r IN (SELECT observation_id FROM price_observation
            WHERE  observation_id BETWEEN 157694 AND 157793) LOOP
    UPDATE price_observation SET price_rwf = price_rwf WHERE observation_id = r.observation_id;
  END LOOP;
END;
/

ALTER SESSION SET SQL_TRACE = FALSE;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- TX2: set based, in a NEW session: otherwise the trigger's SQL, already
-- parsed during TX1, would appear in TX2's trace file without its text and
-- TKPROF could not report it.
-- ---------------------------------------------------------------------------
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
EXEC pkg_rule_clock.set_test_date(DATE '2026-12-12')
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'tx2_set_based';
COLUMN tracefile NEW_VALUE tx2_file FORMAT A90
SELECT value AS tracefile FROM v$diag_info WHERE name = 'Default Trace File';
ALTER SESSION SET SQL_TRACE = TRUE;

UPDATE price_observation SET price_rwf = price_rwf WHERE observation_id BETWEEN 157694 AND 157793;

ALTER SESSION SET SQL_TRACE = FALSE;
ROLLBACK;

EXEC pkg_rule_clock.clear_test_date

-- Format both trace files (sys=no hides Oracle's own dictionary SQL)
HOST tkprof "&tx1_file" trace/tx1_row_by_row.prf sys=no sort=exeela,fchela,prsela
HOST tkprof "&tx2_file" trace/tx2_set_based.prf sys=no sort=exeela,fchela,prsela

-- What the audit log recorded: one ALLOWED row per statement
COLUMN message FORMAT A70
SELECT result, operation, COUNT(*) AS attempts_logged
FROM   operation_audit_log
WHERE  action_date > SYSTIMESTAMP - INTERVAL '5' MINUTE AND rule_date = DATE '2026-12-12'
GROUP  BY result, operation;

SPOOL OFF
EXIT
