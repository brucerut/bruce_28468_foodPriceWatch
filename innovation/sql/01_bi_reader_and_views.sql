-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : innovation/sql/01_bi_reader_and_views.sql  (Phase VII - innovation)
-- Purpose    : Prepare the PDB for the Power BI dashboard:
--                3 read-only views the dashboard reads (prices, alerts, audit)
--                role PW_BI_ROLE with SELECT on those 3 views only
--                user BI_READER (the account Power BI logs in with)
--              BI_READER cannot change any data and cannot run any procedure,
--              so the dashboard can only show what the PL/SQL rules allowed in.
-- Run as     : sqlplus /nolog @innovation/sql/01_bi_reader_and_views.sql
--              Asks for the bruce_admin password and a password for bi_reader;
--              neither is stored in this repository.
-- Output     : screenshots/p7_01_bi_reader_output.txt
-- =============================================================================
SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
SPOOL screenshots/p7_01_bi_reader_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- 1. Prices: one row per observation, with names and the market's location (map)
CREATE OR REPLACE VIEW vw_bi_prices AS
SELECT r.observation_id, r.obs_month, r.province_name, r.district_name, r.market_name,
       m.latitude, m.longitude, r.category_name, r.commodity_name, r.unit_name,
       r.price_type_name, r.price_rwf, r.price_usd
FROM   vw_price_report r
JOIN   price_observation o ON o.observation_id = r.observation_id
JOIN   market m            ON m.market_id      = o.market_id
WITH READ ONLY;

-- 2. Alerts: every price-spike alert with what, where and when
CREATE OR REPLACE VIEW vw_bi_alerts AS
SELECT a.alert_id, o.obs_month, d.district_name, m.market_name, k.commodity_name,
       a.previous_price_rwf, o.price_rwf AS current_price_rwf, a.pct_change,
       a.threshold_pct, a.status, CAST(a.created_at AS DATE) AS created_on
FROM   price_alert a
JOIN   price_observation o ON o.observation_id = a.observation_id
JOIN   market m            ON m.market_id      = o.market_id
LEFT   JOIN district d     ON d.district_id    = m.district_id
JOIN   commodity k         ON k.commodity_id   = o.commodity_id
WITH READ ONLY;

-- 3. Security: every data-change attempt from the Phase VI audit log
CREATE OR REPLACE VIEW vw_bi_audit AS
SELECT audit_id, username, action_date, TRUNC(action_date) AS action_day,
       table_name, operation, result, message
FROM   operation_audit_log
WITH READ ONLY;

-- Role and user (re-runnable)
BEGIN
  FOR u IN (SELECT username FROM all_users WHERE username = 'BI_READER') LOOP
    EXECUTE IMMEDIATE 'DROP USER bi_reader CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role = 'PW_BI_ROLE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE pw_bi_role';
  END LOOP;
END;
/
CREATE ROLE pw_bi_role;
GRANT CREATE SESSION        TO pw_bi_role;
GRANT SELECT ON vw_bi_prices TO pw_bi_role;
GRANT SELECT ON vw_bi_alerts TO pw_bi_role;
GRANT SELECT ON vw_bi_audit  TO pw_bi_role;

CREATE USER bi_reader IDENTIFIED BY "&&bi_pw" DEFAULT TABLESPACE pricewatch_data QUOTA 0 ON pricewatch_data;
GRANT pw_bi_role TO bi_reader;

-- What bi_reader can do: SELECT on 3 views, nothing else
COLUMN grantee    FORMAT A12
COLUMN privilege  FORMAT A10
COLUMN table_name FORMAT A16
SELECT grantee, privilege, table_name FROM user_tab_privs_made
WHERE  grantee = 'PW_BI_ROLE' ORDER BY table_name;

SELECT 'vw_bi_prices' AS view_name, COUNT(*) AS rows_visible FROM vw_bi_prices
UNION ALL SELECT 'vw_bi_alerts', COUNT(*) FROM vw_bi_alerts
UNION ALL SELECT 'vw_bi_audit',  COUNT(*) FROM vw_bi_audit;

-- Prove it: bi_reader can read but cannot change anything
CONNECT bi_reader/&&bi_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET SERVEROUTPUT ON
DECLARE
  v_rows PLS_INTEGER;
  PROCEDURE try(p_label VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 34) || '-> allowed (WRONG)');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 34) || '-> ' || SQLERRM);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('user ' || USER || ' in ' || SYS_CONTEXT('USERENV', 'CON_NAME'));
  SELECT COUNT(*) INTO v_rows FROM bruce_admin.vw_bi_prices;
  DBMS_OUTPUT.PUT_LINE(RPAD('read vw_bi_prices', 34) || '-> ' || v_rows || ' rows');
  try('read the base table directly', 'SELECT COUNT(*) FROM bruce_admin.price_observation');
  try('DELETE through the view',      'DELETE FROM bruce_admin.vw_bi_prices WHERE ROWNUM = 1');
  try('UPDATE an alert',              'UPDATE bruce_admin.price_alert SET status = ''CLOSED''');
  try('call sp_resolve_alert',        'BEGIN bruce_admin.sp_resolve_alert(1, ''CLOSED'', ''x'', ''x''); END;');
END;
/

SPOOL OFF
