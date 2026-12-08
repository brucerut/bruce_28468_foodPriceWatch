-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/dml/07_load_tables.sql  (Phase IV - Task 9)
-- Purpose    : Move the cleaned staging data into the 3NF tables, parent tables
--              first, then child tables, so every foreign key finds its parent.
--              Constraints stay ENABLED during the load.
-- Run as     : bruce_admin, after 06_clean.sql:
--                sqlplus /nolog @database/dml/07_load_tables.sql
-- =============================================================================
-- Surrogate ids of the lookup tables are assigned alphabetically (as stated in
-- Phase II), then each identity column is moved past the highest id so new
-- rows continue the sequence. observation_id = raw line number - 1, so every
-- row can be traced back to its line in data/raw/wfp_food_prices_rwa.csv.
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 100
SET TIMING ON
SPOOL screenshots/p4_07_load_tables_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- Re-runnable: empty the tables, children first.
DELETE FROM price_alert;
DELETE FROM observation_flag;
DELETE FROM price_observation;
DELETE FROM price_threshold;
DELETE FROM exchange_rate;
DELETE FROM commodity;
DELETE FROM market;
DELETE FROM district;
DELETE FROM province;
DELETE FROM category;
DELETE FROM unit;
DELETE FROM price_type;
DELETE FROM price_flag;

-- ---------------------------------------------------------------------------
-- Level 1 parents: no foreign keys
-- ---------------------------------------------------------------------------
INSERT INTO province (province_id, province_name)
SELECT ROW_NUMBER() OVER (ORDER BY name), name
FROM  (SELECT admin1 AS name FROM stg_markets_clean
       UNION SELECT admin1 FROM stg_prices_clean);

INSERT INTO category (category_id, category_name)
SELECT ROW_NUMBER() OVER (ORDER BY category), category
FROM  (SELECT DISTINCT category FROM stg_prices_clean);

INSERT INTO unit (unit_id, unit_name)
SELECT ROW_NUMBER() OVER (ORDER BY unit), unit
FROM  (SELECT DISTINCT unit FROM stg_prices_clean);

INSERT INTO price_type (price_type_id, price_type_name)
SELECT ROW_NUMBER() OVER (ORDER BY pricetype), pricetype
FROM  (SELECT DISTINCT pricetype FROM stg_prices_clean);

-- The two flag values come from splitting "actual,aggregate".
INSERT INTO price_flag (flag_id, flag_name) VALUES (1, 'actual');
INSERT INTO price_flag (flag_id, flag_name) VALUES (2, 'aggregate');

-- One RWF/USD rate per month: the median of price / usdprice in the raw file.
INSERT INTO exchange_rate (rate_month, rwf_per_usd)
SELECT obs_month, ROUND(MEDIAN(price_n / usdprice_n), 2)
FROM   stg_prices_clean
WHERE  usdprice_n > 0
GROUP  BY obs_month;

-- ---------------------------------------------------------------------------
-- Level 2
-- ---------------------------------------------------------------------------
INSERT INTO district (district_id, district_name, province_id)
SELECT ROW_NUMBER() OVER (ORDER BY d.name), d.name, p.province_id
FROM  (SELECT admin2 AS name, MIN(admin1) AS province
       FROM  (SELECT admin2, admin1 FROM stg_markets_clean WHERE admin2 IS NOT NULL
              UNION SELECT admin2, admin1 FROM stg_prices_clean)
       GROUP BY admin2) d
JOIN   province p ON p.province_name = d.province;

INSERT INTO commodity (commodity_id, commodity_name, category_id, unit_id)
SELECT s.commodity_id_n, s.commodity, c.category_id, u.unit_id
FROM  (SELECT DISTINCT commodity_id_n, commodity, category, unit FROM stg_prices_clean) s
JOIN   category c ON c.category_name = s.category
JOIN   unit     u ON u.unit_name     = s.unit;

-- ---------------------------------------------------------------------------
-- Level 3: all 320 markets (211 have no prices yet); Hepfu keeps district NULL
-- ---------------------------------------------------------------------------
INSERT INTO market (market_id, market_name, district_id, latitude, longitude)
SELECT m.market_id_n, m.market, d.district_id, m.latitude_n, m.longitude_n
FROM   stg_markets_clean m
LEFT   JOIN district d ON d.district_name = m.admin2;

INSERT INTO price_threshold (commodity_id, max_increase_pct)
SELECT commodity_id,
       CASE WHEN commodity_name IN ('Maize', 'Beans (dry)', 'Rice (local)', 'Potatoes (Irish)', 'Cassava flour')
            THEN 20   -- staple foods: alert earlier
            ELSE 25 END
FROM   commodity;

-- ---------------------------------------------------------------------------
-- Level 4: price observations (157,793), then their flags
-- ---------------------------------------------------------------------------
INSERT /*+ APPEND */ INTO price_observation
       (observation_id, market_id, commodity_id, price_type_id, obs_month, price_rwf, entered_by)
SELECT s.line_no - 1, s.market_id_n, s.commodity_id_n, t.price_type_id, s.obs_month, s.price_n, 'WFP_LOAD'
FROM   stg_prices_clean s
JOIN   price_type t ON t.price_type_name = s.pricetype;
COMMIT;

-- "actual,aggregate" becomes two junction rows.
INSERT /*+ APPEND */ INTO observation_flag (observation_id, flag_id)
SELECT s.line_no - 1, f.flag_id
FROM   stg_prices_clean s
JOIN   price_flag f ON INSTR(',' || s.priceflag || ',', ',' || f.flag_name || ',') > 0;
COMMIT;

-- ---------------------------------------------------------------------------
-- Move identity columns past the loaded ids
-- ---------------------------------------------------------------------------
ALTER TABLE province          MODIFY province_id    GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE district          MODIFY district_id    GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE category          MODIFY category_id    GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE unit              MODIFY unit_id        GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE price_type        MODIFY price_type_id  GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE price_flag        MODIFY flag_id        GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);
ALTER TABLE price_observation MODIFY observation_id GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE);

-- Fresh optimizer statistics for the plans in 03_indexes.sql
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER);
END;
/

WHENEVER SQLERROR CONTINUE
SET TIMING OFF

-- Row counts per table (parents first)
SELECT 'PROVINCE' AS table_name, COUNT(*) AS row_count FROM province UNION ALL
SELECT 'DISTRICT',          COUNT(*) FROM district          UNION ALL
SELECT 'MARKET',            COUNT(*) FROM market            UNION ALL
SELECT 'CATEGORY',          COUNT(*) FROM category          UNION ALL
SELECT 'UNIT',              COUNT(*) FROM unit              UNION ALL
SELECT 'COMMODITY',         COUNT(*) FROM commodity         UNION ALL
SELECT 'PRICE_TYPE',        COUNT(*) FROM price_type        UNION ALL
SELECT 'PRICE_FLAG',        COUNT(*) FROM price_flag        UNION ALL
SELECT 'EXCHANGE_RATE',     COUNT(*) FROM exchange_rate     UNION ALL
SELECT 'PRICE_THRESHOLD',   COUNT(*) FROM price_threshold   UNION ALL
SELECT 'PRICE_OBSERVATION', COUNT(*) FROM price_observation UNION ALL
SELECT 'OBSERVATION_FLAG',  COUNT(*) FROM observation_flag  UNION ALL
SELECT 'PRICE_ALERT',       COUNT(*) FROM price_alert       UNION ALL
SELECT 'AUDIT_LOG',         COUNT(*) FROM audit_log;

-- The ids match Phase II (Eastern Province = 1, Gatsibo = 5, Rubavu = 25,
-- cereals and tubers = 1, KG = 1, Retail = 1, actual = 1)
COLUMN district_name FORMAT A12
COLUMN province_name FORMAT A18
SELECT d.district_id, d.district_name, p.province_id, p.province_name
FROM   district d JOIN province p ON p.province_id = d.province_id
WHERE  d.district_name IN ('Gatsibo', 'Rubavu');

-- Raw line 152726 is observation 152725, with both of its flags
COLUMN market_name    FORMAT A10
COLUMN commodity_name FORMAT A10
COLUMN flags          FORMAT A20
SELECT o.observation_id, m.market_name, c.commodity_name, o.obs_month, o.price_rwf,
       LISTAGG(f.flag_name, ',') WITHIN GROUP (ORDER BY f.flag_id) AS flags
FROM   price_observation o
JOIN   market m           ON m.market_id = o.market_id
JOIN   commodity c        ON c.commodity_id = o.commodity_id
JOIN   observation_flag x ON x.observation_id = o.observation_id
JOIN   price_flag f       ON f.flag_id = x.flag_id
WHERE  o.observation_id = 152725
GROUP  BY o.observation_id, m.market_name, c.commodity_name, o.obs_month, o.price_rwf;

SPOOL OFF
EXIT
