-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/run_alert_job_2026.sql  (Phase V - run the alert job)
-- Purpose    : Run the monthly spike check (pkg_price_watch.generate_alerts_bulk)
--              for every month of 2026 that has prices and COMMIT the alerts,
--              as the nightly job would have done. The caller (this script)
--              owns the transaction: one COMMIT after all months succeed.
-- Run as     : sqlplus /nolog @plsql/run_alert_job_2026.sql
--              Run it before the Phase VI triggers exist, or on a weekend.
-- Output     : screenshots/p5_06_alert_job_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200 PAGESIZE 100 FEEDBACK OFF
SPOOL screenshots/p5_06_alert_job_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

DECLARE
  v_created PLS_INTEGER;
  v_total   PLS_INTEGER := 0;
  v_msg     VARCHAR2(4000);
BEGIN
  FOR m IN (SELECT DISTINCT obs_month FROM price_observation
            WHERE  obs_month >= DATE '2026-01-01' ORDER BY obs_month) LOOP
    v_created := 0;
    pkg_price_watch.generate_alerts_bulk(m.obs_month, 500, v_created, v_msg);
    v_total := v_total + v_created;
    DBMS_OUTPUT.PUT_LINE(v_msg);
  END LOOP;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('COMMITTED: ' || v_total || ' alerts for 2026');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Job failed, nothing kept: ' || SQLERRM);
END;
/

COLUMN commodity_name FORMAT A24
SELECT TO_CHAR(o.obs_month, 'YYYY-MM') AS month, COUNT(*) AS alerts,
       ROUND(AVG(a.pct_change), 1) AS avg_increase_pct, MAX(a.pct_change) AS max_increase_pct
FROM   price_alert a JOIN price_observation o ON o.observation_id = a.observation_id
GROUP  BY TO_CHAR(o.obs_month, 'YYYY-MM')
ORDER  BY month;

SPOOL OFF
EXIT
