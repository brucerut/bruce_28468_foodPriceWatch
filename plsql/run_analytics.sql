-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/run_analytics.sql  (Phase V - run the window-function analyses)
-- Purpose    : Run the 4 analytics queries in plsql/analytics/ on the real data
--              and save the first rows of each result (SET ROWLIMIT) with timing.
-- Run as     : sqlplus /nolog @plsql/run_analytics.sql
-- Output     : screenshots/p5_07_analytics_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET LINESIZE 250 PAGESIZE 100 FEEDBACK ON TIMING ON
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM';
SPOOL screenshots/p5_07_analytics_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

COLUMN province_name   FORMAT A16
COLUMN district_name   FORMAT A12
COLUMN market_name     FORMAT A16
COLUMN commodity_name  FORMAT A20
COLUMN unit_name       FORMAT A4
COLUMN price_type_name FORMAT A7
COLUMN prev_obs_month  FORMAT A7
SET ROWLIMIT 12

PROMPT ===== Q1 (LAG): which market-commodity prices jumped above their threshold? (latest first)
@plsql/analytics/01_q1_mom_spikes_lag.sql

PROMPT ===== Q2 (RANK / DENSE_RANK): which markets are most expensive in each province and month?
@plsql/analytics/02_q2_market_rankings_rank.sql

PROMPT ===== Q3 (SUM OVER): how are alerts accumulating per district?
@plsql/analytics/03_q3_cumulative_alerts_sum.sql

PROMPT ===== Q4 (AVG OVER + LAG): is today's price above its 3-month average?
@plsql/analytics/04_q4_rolling_avg_comparison.sql

SET ROWLIMIT OFF
SPOOL OFF
EXIT
