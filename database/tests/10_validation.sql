-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/tests/10_validation.sql  (Phase IV - Task 10)
-- Purpose    : Validate the load: row counts staging vs tables (with every
--              difference explained), no orphan child rows, all constraints
--              ENABLED and VALIDATED, totals unchanged, plus join / GROUP BY /
--              subquery tests on the loaded data.
-- Run as     : bruce_admin:  sqlplus /nolog @database/tests/10_validation.sql
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 220 PAGESIZE 100
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p4_10_validation_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- ===========================================================================
-- 1. Row counts: raw staging -> cleaned staging -> table
-- ===========================================================================
COLUMN target_table FORMAT A18
COLUMN explanation  FORMAT A70
SELECT 'PRICE_OBSERVATION' AS target_table,
       (SELECT COUNT(*) FROM stg_prices)        AS staged,
       (SELECT COUNT(*) FROM stg_prices_clean)  AS cleaned,
       (SELECT COUNT(*) FROM price_observation) AS loaded,
       'one row per raw price line; nothing removed by cleaning' AS explanation
FROM dual UNION ALL
SELECT 'OBSERVATION_FLAG',
       (SELECT COUNT(*) FROM stg_prices),
       (SELECT COUNT(*) + SUM(CASE WHEN INSTR(priceflag, ',') > 0 THEN 1 ELSE 0 END) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM observation_flag),
       '157,793 rows + 6,520 second flags from "actual,aggregate"'
FROM dual UNION ALL
SELECT 'MARKET',
       (SELECT COUNT(*) FROM stg_markets), (SELECT COUNT(*) FROM stg_markets_clean),
       (SELECT COUNT(*) FROM market),
       'all 320 markets, including 211 with no prices'
FROM dual UNION ALL
SELECT 'DISTRICT',
       (SELECT COUNT(DISTINCT admin2) FROM stg_markets),
       (SELECT COUNT(DISTINCT admin2) FROM stg_markets_clean),
       (SELECT COUNT(*) FROM district),
       'raw 31 = 30 districts + placeholder text (cleaned away)'
FROM dual UNION ALL
SELECT 'PROVINCE',
       (SELECT COUNT(DISTINCT admin1) FROM stg_prices), (SELECT COUNT(DISTINCT admin1) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM province), 'distinct admin1'
FROM dual UNION ALL
SELECT 'COMMODITY',
       (SELECT COUNT(DISTINCT commodity_id) FROM stg_prices), (SELECT COUNT(DISTINCT commodity_id_n) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM commodity), 'distinct commodity_id'
FROM dual UNION ALL
SELECT 'CATEGORY',
       (SELECT COUNT(DISTINCT category) FROM stg_prices), (SELECT COUNT(DISTINCT category) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM category), 'distinct category'
FROM dual UNION ALL
SELECT 'UNIT',
       (SELECT COUNT(DISTINCT unit) FROM stg_prices), (SELECT COUNT(DISTINCT unit) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM unit), 'distinct unit'
FROM dual UNION ALL
SELECT 'PRICE_TYPE',
       (SELECT COUNT(DISTINCT pricetype) FROM stg_prices), (SELECT COUNT(DISTINCT pricetype) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM price_type), 'Retail, Wholesale'
FROM dual UNION ALL
SELECT 'PRICE_FLAG',
       (SELECT COUNT(DISTINCT priceflag) FROM stg_prices), (SELECT COUNT(DISTINCT priceflag) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM price_flag), 'raw 3 values (incl. the combined one) -> 2 atomic flags'
FROM dual UNION ALL
SELECT 'EXCHANGE_RATE',
       (SELECT COUNT(DISTINCT raw_date) FROM stg_prices), (SELECT COUNT(DISTINCT obs_month) FROM stg_prices_clean),
       (SELECT COUNT(*) FROM exchange_rate), 'one rate per month that has prices'
FROM dual UNION ALL
SELECT 'PRICE_THRESHOLD',
       NULL, NULL, (SELECT COUNT(*) FROM price_threshold), 'one per commodity (not in the raw file)'
FROM dual;

-- Totals are identical, so no value changed on the way in
SELECT (SELECT SUM(price_n)   FROM stg_prices_clean)  AS staging_total_rwf,
       (SELECT SUM(price_rwf) FROM price_observation) AS table_total_rwf
FROM   dual;

-- ===========================================================================
-- 2. No child row without its parent (every count must be 0)
-- ===========================================================================
COLUMN foreign_key FORMAT A40
SELECT 'fk_district_province' AS foreign_key, COUNT(*) AS orphans
FROM   district c WHERE NOT EXISTS (SELECT 1 FROM province p WHERE p.province_id = c.province_id)
UNION ALL
SELECT 'fk_market_district', COUNT(*)
FROM   market c WHERE c.district_id IS NOT NULL
AND    NOT EXISTS (SELECT 1 FROM district p WHERE p.district_id = c.district_id)
UNION ALL
SELECT 'fk_commodity_category', COUNT(*)
FROM   commodity c WHERE NOT EXISTS (SELECT 1 FROM category p WHERE p.category_id = c.category_id)
UNION ALL
SELECT 'fk_commodity_unit', COUNT(*)
FROM   commodity c WHERE NOT EXISTS (SELECT 1 FROM unit p WHERE p.unit_id = c.unit_id)
UNION ALL
SELECT 'fk_price_observation_market', COUNT(*)
FROM   price_observation c WHERE NOT EXISTS (SELECT 1 FROM market p WHERE p.market_id = c.market_id)
UNION ALL
SELECT 'fk_price_observation_commodity', COUNT(*)
FROM   price_observation c WHERE NOT EXISTS (SELECT 1 FROM commodity p WHERE p.commodity_id = c.commodity_id)
UNION ALL
SELECT 'fk_price_observation_price_type', COUNT(*)
FROM   price_observation c WHERE NOT EXISTS (SELECT 1 FROM price_type p WHERE p.price_type_id = c.price_type_id)
UNION ALL
SELECT 'fk_observation_flag_price_observation', COUNT(*)
FROM   observation_flag c WHERE NOT EXISTS (SELECT 1 FROM price_observation p WHERE p.observation_id = c.observation_id)
UNION ALL
SELECT 'fk_observation_flag_price_flag', COUNT(*)
FROM   observation_flag c WHERE NOT EXISTS (SELECT 1 FROM price_flag p WHERE p.flag_id = c.flag_id)
UNION ALL
SELECT 'fk_price_threshold_commodity', COUNT(*)
FROM   price_threshold c WHERE NOT EXISTS (SELECT 1 FROM commodity p WHERE p.commodity_id = c.commodity_id)
UNION ALL
SELECT 'fk_price_alert_price_observation', COUNT(*)
FROM   price_alert c WHERE NOT EXISTS (SELECT 1 FROM price_observation p WHERE p.observation_id = c.observation_id);

-- Every price has at least one flag (PRICE_OBSERVATION 1 -> 1..N OBSERVATION_FLAG)
SELECT COUNT(*) AS observations_without_flag
FROM   price_observation o
WHERE  NOT EXISTS (SELECT 1 FROM observation_flag f WHERE f.observation_id = o.observation_id);

-- Allowed NULL district: the one market whose district is unknown (Hepfu)
COLUMN market_name FORMAT A18
SELECT market_id, market_name, district_id FROM market WHERE district_id IS NULL;

-- ===========================================================================
-- 3. Constraints are still ENABLED and VALIDATED after the load
-- ===========================================================================
SELECT COUNT(*) AS table_constraints,
       SUM(CASE WHEN status = 'ENABLED' AND validated = 'VALIDATED' THEN 1 ELSE 0 END) AS enabled_and_validated,
       SUM(CASE WHEN status <> 'ENABLED' OR validated <> 'VALIDATED' THEN 1 ELSE 0 END) AS problems
FROM   user_constraints
WHERE  constraint_type IN ('P', 'U', 'R', 'C') AND table_name NOT LIKE 'STG%';

-- ===========================================================================
-- 4. Join, GROUP BY and subquery tests on the loaded data
-- ===========================================================================
COLUMN province_name  FORMAT A18
COLUMN district_name  FORMAT A12
COLUMN commodity_name FORMAT A16

-- 4a. JOIN (5 tables) + GROUP BY: average retail Maize price per province, 2025
SELECT p.province_name, COUNT(*) AS prices, ROUND(AVG(o.price_rwf), 2) AS avg_maize_rwf_2025
FROM   price_observation o
JOIN   market m   ON m.market_id = o.market_id
JOIN   district d ON d.district_id = m.district_id
JOIN   province p ON p.province_id = d.province_id
JOIN   commodity k ON k.commodity_id = o.commodity_id
WHERE  k.commodity_name = 'Maize' AND o.price_type_id = 1
AND    o.obs_month BETWEEN DATE '2025-01-01' AND DATE '2025-12-01'
GROUP  BY p.province_name
ORDER  BY avg_maize_rwf_2025 DESC;

-- 4b. Subquery: markets whose Aug 2026 Beans (dry) price is above the national average
SELECT m.market_name, d.district_name, o.price_rwf
FROM   price_observation o
JOIN   market m ON m.market_id = o.market_id
LEFT   JOIN district d ON d.district_id = m.district_id
WHERE  o.commodity_id = 262 AND o.obs_month = DATE '2026-08-01' AND o.price_type_id = 1
AND    o.price_rwf > (SELECT AVG(price_rwf) FROM price_observation
                      WHERE  commodity_id = 262 AND obs_month = DATE '2026-08-01' AND price_type_id = 1)
ORDER  BY o.price_rwf DESC;

-- 4c. NOT EXISTS subquery: how many markets never reported a price
SELECT COUNT(*) AS markets_without_prices
FROM   market m
WHERE  NOT EXISTS (SELECT 1 FROM price_observation o WHERE o.market_id = m.market_id);

SPOOL OFF
EXIT
