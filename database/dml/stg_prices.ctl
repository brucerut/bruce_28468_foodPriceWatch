-- =============================================================================
-- Name: Bruce RUTAGENGWA | Student ID: 28468 | Group: C | Project: Rwanda Food Price Watch
-- SQL*Loader control file for data/raw/wfp_food_prices_rwa.csv -> STG_PRICES
-- Every field is loaded as text so that no row is rejected; quoted values such
-- as "meat, fish and eggs" and "actual,aggregate" keep their commas.
-- line_no = the line number in the raw file (header = line 1).
-- =============================================================================
OPTIONS (SKIP=1, ERRORS=0, ROWS=5000, BINDSIZE=10000000, READSIZE=10000000)
LOAD DATA
CHARACTERSET UTF8
INFILE 'data/raw/wfp_food_prices_rwa.csv' "STR '\r\n'"
APPEND
INTO TABLE stg_prices
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  raw_date      CHAR(40),
  admin1        CHAR(100),
  admin2        CHAR(100),
  market        CHAR(100),
  market_id     CHAR(40),
  latitude      CHAR(40),
  longitude     CHAR(40),
  category      CHAR(100),
  commodity     CHAR(100),
  commodity_id  CHAR(40),
  unit          CHAR(40),
  priceflag     CHAR(40),
  pricetype     CHAR(40),
  currency      CHAR(40),
  price         CHAR(40),
  usdprice      CHAR(40),
  line_no       RECNUM
)
