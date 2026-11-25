-- =============================================================================
-- Name: Bruce RUTAGENGWA | Student ID: 28468 | Group: C | Project: Rwanda Food Price Watch
-- SQL*Loader control file for data/raw/wfp_markets_rwa.csv -> STG_MARKETS
-- Every field is loaded as text so that no row is rejected.
-- =============================================================================
OPTIONS (SKIP=1, ERRORS=0)
LOAD DATA
CHARACTERSET UTF8
INFILE 'data/raw/wfp_markets_rwa.csv' "STR '\r\n'"
APPEND
INTO TABLE stg_markets
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  market_id    CHAR(40),
  market       CHAR(100),
  countryiso3  CHAR(40),
  admin1       CHAR(100),
  admin2       CHAR(100),
  latitude     CHAR(40),
  longitude    CHAR(40),
  line_no      RECNUM
)
