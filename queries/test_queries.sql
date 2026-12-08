-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : queries/test_queries.sql  (Phase IV - test queries)
-- Purpose    : Test the loaded database with joins, GROUP BY, subqueries and
--              the views. Read-only: nothing is changed.
-- Run as     : bruce_admin:  sqlplus /nolog @queries/test_queries.sql
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 100
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p4_test_queries_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

COLUMN province_name  FORMAT A18
COLUMN district_name  FORMAT A12
COLUMN market_name    FORMAT A18
COLUMN category_name  FORMAT A22
COLUMN commodity_name FORMAT A24

-- ---------------------------------------------------------------------------
-- Q1. JOIN: the 10 most expensive retail items in Kigali City in the latest
--     month that has Kigali prices
-- ---------------------------------------------------------------------------
SELECT m.market_name, k.commodity_name, u.unit_name, o.price_rwf
FROM   price_observation o
JOIN   market m    ON m.market_id = o.market_id
JOIN   district d  ON d.district_id = m.district_id
JOIN   province p  ON p.province_id = d.province_id
JOIN   commodity k ON k.commodity_id = o.commodity_id
JOIN   unit u      ON u.unit_id = k.unit_id
WHERE  p.province_name = 'Kigali City' AND o.price_type_id = 1
AND    o.obs_month = (SELECT MAX(o2.obs_month) FROM price_observation o2
                      JOIN market m2 ON m2.market_id = o2.market_id
                      JOIN district d2 ON d2.district_id = m2.district_id
                      WHERE d2.province_id = p.province_id)
ORDER  BY o.price_rwf DESC
FETCH FIRST 10 ROWS ONLY;

-- ---------------------------------------------------------------------------
-- Q2. GROUP BY + HAVING: categories with more than 10,000 prices, with their
--     number of commodities and markets
-- ---------------------------------------------------------------------------
SELECT c.category_name,
       COUNT(DISTINCT k.commodity_id) AS commodities,
       COUNT(DISTINCT o.market_id)    AS markets,
       COUNT(*)                       AS prices
FROM   price_observation o
JOIN   commodity k ON k.commodity_id = o.commodity_id
JOIN   category c  ON c.category_id = k.category_id
GROUP  BY c.category_name
HAVING COUNT(*) > 10000
ORDER  BY prices DESC;

-- ---------------------------------------------------------------------------
-- Q3. GROUP BY per year: how many prices WFP collected (shows the uneven coverage)
-- ---------------------------------------------------------------------------
SELECT EXTRACT(YEAR FROM obs_month) AS year, COUNT(*) AS prices, COUNT(DISTINCT market_id) AS markets
FROM   price_observation
GROUP  BY EXTRACT(YEAR FROM obs_month)
ORDER  BY year;

-- ---------------------------------------------------------------------------
-- Q4. Subquery (IN): staple commodities that have a 20 % alert threshold
-- ---------------------------------------------------------------------------
SELECT k.commodity_name, t.max_increase_pct
FROM   commodity k JOIN price_threshold t ON t.commodity_id = k.commodity_id
WHERE  k.commodity_id IN (SELECT commodity_id FROM price_threshold WHERE max_increase_pct = 20)
ORDER  BY k.commodity_name;

-- ---------------------------------------------------------------------------
-- Q5. Correlated subquery: each district's most expensive market for retail
--     Maize in 2025 (average over the year)
-- ---------------------------------------------------------------------------
SELECT d.district_name, m.market_name, ROUND(AVG(o.price_rwf), 2) AS avg_maize_2025
FROM   price_observation o
JOIN   market m   ON m.market_id = o.market_id
JOIN   district d ON d.district_id = m.district_id
WHERE  o.commodity_id = 51 AND o.price_type_id = 1
AND    o.obs_month BETWEEN DATE '2025-01-01' AND DATE '2025-12-01'
GROUP  BY d.district_name, m.market_name, d.district_id
HAVING AVG(o.price_rwf) = (
         SELECT MAX(AVG(o2.price_rwf))
         FROM   price_observation o2 JOIN market m2 ON m2.market_id = o2.market_id
         WHERE  m2.district_id = d.district_id AND o2.commodity_id = 51 AND o2.price_type_id = 1
         AND    o2.obs_month BETWEEN DATE '2025-01-01' AND DATE '2025-12-01'
         GROUP  BY o2.market_id)
ORDER  BY avg_maize_2025 DESC
FETCH FIRST 10 ROWS ONLY;

-- ---------------------------------------------------------------------------
-- Q6. Subquery in FROM + analytic LAG: month-on-month increases above the
--     commodity's threshold in July and August 2026 (the rule Phase V automates)
-- ---------------------------------------------------------------------------
SELECT m.market_name, k.commodity_name, x.obs_month, x.previous_price, x.price_rwf,
       x.pct_change, t.max_increase_pct AS threshold_pct
FROM  (SELECT o.market_id, o.commodity_id, o.obs_month, o.price_rwf,
              LAG(o.price_rwf) OVER (PARTITION BY o.market_id, o.commodity_id, o.price_type_id
                                     ORDER BY o.obs_month) AS previous_price,
              ROUND(100 * (o.price_rwf / LAG(o.price_rwf) OVER (PARTITION BY o.market_id, o.commodity_id, o.price_type_id
                                                                ORDER BY o.obs_month) - 1), 2) AS pct_change
       FROM   price_observation o
       WHERE  o.obs_month >= DATE '2026-06-01') x
JOIN   price_threshold t ON t.commodity_id = x.commodity_id
JOIN   market m          ON m.market_id = x.market_id
JOIN   commodity k       ON k.commodity_id = x.commodity_id
WHERE  x.obs_month >= DATE '2026-07-01' AND x.pct_change > t.max_increase_pct
ORDER  BY x.pct_change DESC
FETCH FIRST 10 ROWS ONLY;

-- ---------------------------------------------------------------------------
-- Q7. Views: the reporting view (Gisenyi now shows district Rubavu) and the
--     monthly summary (Beans (dry), retail, 2026)
-- ---------------------------------------------------------------------------
SELECT obs_month, province_name, district_name, market_name, commodity_name, price_rwf, price_usd
FROM   vw_price_report
WHERE  market_name = 'Gisenyi' AND obs_month = (SELECT MAX(obs_month) FROM price_observation WHERE market_id = 1063)
ORDER  BY commodity_name
FETCH FIRST 5 ROWS ONLY;

SELECT obs_month, markets_reporting, avg_price_rwf, min_price_rwf, max_price_rwf
FROM   vw_monthly_commodity_summary
WHERE  commodity_name = 'Beans (dry)' AND price_type_name = 'Retail' AND obs_month >= DATE '2026-01-01'
ORDER  BY obs_month;

SPOOL OFF
EXIT
