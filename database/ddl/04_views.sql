-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/ddl/04_views.sql  (Phase IV - Task 6)
-- Purpose    : Create the project views and query each one.
-- Run as     : bruce_admin, after the data is loaded:
--                sqlplus /nolog @database/ddl/04_views.sql
-- =============================================================================
--   vw_price_report               reporting view, 9 tables joined  - WITH READ ONLY
--   vw_monthly_commodity_summary  summary view, GROUP BY commodity, type, month
--   vw_district_category_summary  summary view, GROUP BY district and category
--   vw_retail_price_entry         data-entry view for retail prices - WITH CHECK OPTION
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 220 PAGESIZE 100
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p4_04_views_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

WHENEVER SQLERROR EXIT FAILURE

-- ---------------------------------------------------------------------------
-- 1. Reporting view: one readable row per price, with names instead of ids
--    and the USD price calculated from EXCHANGE_RATE (usdprice is not stored).
--    WITH READ ONLY: it is for reports and Power BI; nobody should be able to
--    change prices through a 9-table join.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_price_report AS
SELECT o.observation_id,
       o.obs_month,
       p.province_name,
       d.district_name,
       m.market_name,
       c.category_name,
       k.commodity_name,
       u.unit_name,
       t.price_type_name,
       o.price_rwf,
       ROUND(o.price_rwf / r.rwf_per_usd, 2) AS price_usd
FROM   price_observation o
JOIN   market m        ON m.market_id     = o.market_id
LEFT   JOIN district d ON d.district_id   = m.district_id
LEFT   JOIN province p ON p.province_id   = d.province_id
JOIN   commodity k     ON k.commodity_id  = o.commodity_id
JOIN   category c      ON c.category_id   = k.category_id
JOIN   unit u          ON u.unit_id       = k.unit_id
JOIN   price_type t    ON t.price_type_id = o.price_type_id
LEFT   JOIN exchange_rate r ON r.rate_month = o.obs_month
WITH READ ONLY CONSTRAINT ro_vw_price_report;

-- ---------------------------------------------------------------------------
-- 2. Summary view: national picture per commodity, price type and month
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_monthly_commodity_summary AS
SELECT k.commodity_name,
       t.price_type_name,
       o.obs_month,
       COUNT(*)                     AS markets_reporting,
       ROUND(AVG(o.price_rwf), 2)   AS avg_price_rwf,
       MIN(o.price_rwf)             AS min_price_rwf,
       MAX(o.price_rwf)             AS max_price_rwf
FROM   price_observation o
JOIN   commodity k  ON k.commodity_id  = o.commodity_id
JOIN   price_type t ON t.price_type_id = o.price_type_id
GROUP  BY k.commodity_name, t.price_type_name, o.obs_month;

-- ---------------------------------------------------------------------------
-- 3. Summary view: how much each district reports, per commodity category
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_district_category_summary AS
SELECT NVL(d.district_name, '(unknown)') AS district_name,
       c.category_name,
       COUNT(*)                          AS observations,
       COUNT(DISTINCT o.market_id)       AS markets,
       MIN(o.obs_month)                  AS first_month,
       MAX(o.obs_month)                  AS last_month
FROM   price_observation o
JOIN   market m        ON m.market_id    = o.market_id
LEFT   JOIN district d ON d.district_id  = m.district_id
JOIN   commodity k     ON k.commodity_id = o.commodity_id
JOIN   category c      ON c.category_id  = k.category_id
GROUP  BY NVL(d.district_name, '(unknown)'), c.category_name;

-- ---------------------------------------------------------------------------
-- 4. Protected data-entry view: the data entry officer enters RETAIL prices
--    (Phase I process). WITH CHECK OPTION rejects any insert or update through
--    this view that would create a row the view cannot see (e.g. Wholesale).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_retail_price_entry AS
SELECT observation_id, market_id, commodity_id, price_type_id, obs_month, price_rwf
FROM   price_observation
WHERE  price_type_id = 1   -- 1 = Retail (PRICE_TYPE ids are fixed, see 07_load_tables.sql)
WITH CHECK OPTION CONSTRAINT ck_vw_retail_price_entry;

WHENEVER SQLERROR CONTINUE

COLUMN view_name FORMAT A30
COLUMN read_only FORMAT A9
SELECT view_name, read_only FROM user_views ORDER BY view_name;

-- ===========================================================================
-- Query each view
-- ===========================================================================
COLUMN province_name   FORMAT A16
COLUMN district_name   FORMAT A13
COLUMN market_name     FORMAT A10
COLUMN category_name   FORMAT A21
COLUMN commodity_name  FORMAT A40
COLUMN unit_name       FORMAT A4
COLUMN price_type_name FORMAT A9

-- 1. Reporting view: Mugera market, January 2025
SELECT obs_month, district_name, market_name, commodity_name, unit_name,
       price_type_name, price_rwf, price_usd
FROM   vw_price_report
WHERE  market_name = 'Mugera' AND obs_month = DATE '2025-01-01'
ORDER  BY commodity_name;

-- 2. Summary view: retail Maize, national figures, Oct 2024 - Mar 2025
SELECT commodity_name, obs_month, markets_reporting, avg_price_rwf, min_price_rwf, max_price_rwf
FROM   vw_monthly_commodity_summary
WHERE  commodity_name = 'Maize' AND price_type_name = 'Retail'
AND    obs_month BETWEEN DATE '2024-10-01' AND DATE '2025-03-01'
ORDER  BY obs_month;

-- 3. Summary view: the 10 districts and categories with the most observations
SELECT district_name, category_name, observations, markets, first_month, last_month
FROM   vw_district_category_summary
ORDER  BY observations DESC
FETCH FIRST 10 ROWS ONLY;

-- 4. Protected view: latest retail entries
SELECT * FROM vw_retail_price_entry ORDER BY observation_id DESC FETCH FIRST 5 ROWS ONLY;

-- ===========================================================================
-- The protections work (each statement below must FAIL)
-- ===========================================================================
-- READ ONLY: no DML through the reporting view -> ORA-42399
UPDATE vw_price_report SET price_rwf = 1 WHERE observation_id = 152725;

-- CHECK OPTION: a Wholesale price (price_type_id 2) cannot be entered through
-- the retail view -> ORA-01402
INSERT INTO vw_retail_price_entry (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 2, DATE '2026-09-01', 450);

ROLLBACK;

SPOOL OFF
EXIT
