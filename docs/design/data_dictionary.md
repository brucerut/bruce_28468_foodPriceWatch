# Data dictionary – Rwanda Food Price Watch (Phase IV, physical design)

**Bruce RUTAGENGWA · 28468 · Group C · INSY 8311 · PDB `c_28468_bruce_pricewatch_db`**

This document extends the Phase II logical dictionary with Oracle data types, sizes, constraints and the reason for each choice. It matches the tables built by [database/ddl/01_create_tables.sql](../../database/ddl/01_create_tables.sql) and [02_constraints.sql](../../database/ddl/02_constraints.sql), and the final ERD [erd.png](erd.png) ([editable source](erd.drawio)). The Phase II logical ERD is kept as [erd_phase2_logical.png](erd_phase2_logical.png).

**Storage:** all 14 tables are in `PRICEWATCH_DATA`. All PK, UQ and other indexes are in `PRICEWATCH_IDX`.

**Constraint names:** `pk_<table>`, `fk_<child>_<parent>`, `uq_<table>_<column>`, `ck_<table>_<column>`, `idx_<table>_<column>`, `vw_<purpose>`. NOT NULL constraints are named `nn_<table>_<column>`, so the database has **no `SYS_C…` names**. In total there are 96 table constraints: 14 PK, 9 UQ, 11 FK, 13 CHECK and 49 NOT NULL, all **ENABLED and VALIDATED** (see `screenshots/p4_08_constraint_tests_output.txt`).

**Changes from Phase II:**
- `MARKET.district_id` is now **nullable**. The raw data has a market (Hepfu) whose district is unknown, and this also lets `ON DELETE SET NULL` keep markets if a district is ever removed.
- New columns: PRICE_OBSERVATION's `entered_by`/`entered_at` defaults, PRICE_THRESHOLD's default of 25, and PRICE_ALERT's default status of `'OPEN'`.

---

## 1. Tables: purpose, normalization and keys

| Table | Purpose (real-world entity or event) | Why it is in 3NF / why it exists | Primary key choice | Must be unique |
|---|---|---|---|---|
| PROVINCE | One of Rwanda's 5 provinces | Removes the transitive dependency market → district → province, so a province name is stored once | Surrogate `province_id` (identity): the raw data has no id, and names can be long or change | `province_name` |
| DISTRICT | One of the 30 districts | Same transitive split; holds only facts about the district | Surrogate `district_id` (identity) | `district_name` |
| MARKET | A market where WFP collects prices | Market facts (name, district, coordinates) depend only on the market, which removes a 2NF partial dependency from the raw rows | **Natural** `market_id`: WFP's own stable id, which lets every row be traced back to the source | `market_name` |
| CATEGORY | A commodity group (e.g. cereals and tubers) | Lookup table: stops the category text repeating on 18 cereal commodities | Surrogate `category_id` | `category_name` |
| UNIT | A unit of measure (KG, L, Sack, Unit) | Lookup table: removes repeated unit text | Surrogate `unit_id` | `unit_name` |
| COMMODITY | A product WFP prices (e.g. Maize) | Name, category and unit depend only on the commodity (2NF) | **Natural** `commodity_id`: WFP's stable id | `commodity_name` |
| PRICE_TYPE | Retail or wholesale | Lookup table: removes repeated text and allows only valid values | Surrogate `price_type_id` | `price_type_name` |
| PRICE_FLAG | How WFP obtained a price (actual / aggregate) | Created to remove the **repeating group** `"actual,aggregate"` (1NF) | Surrogate `flag_id` | `flag_name` |
| PRICE_OBSERVATION | **Event:** one price for one commodity and price type, in one market, in one month | The fact table; the price depends on the whole key (market, commodity, type, month) only (2NF/3NF). `usdprice` and `currency` are not stored | Surrogate `observation_id`: short for FKs, never changes. Loaded as raw line − 1 for traceability | (`market_id`, `commodity_id`, `price_type_id`, `obs_month`) |
| OBSERVATION_FLAG | Which flags a price carries | **Junction table** that resolves the M:N between observations and flags | Composite (`observation_id`, `flag_id`) | the pair |
| EXCHANGE_RATE | RWF per USD for a month | The rate depends only on the month (a partial dependency in the raw rows). It replaces the derived `usdprice` | **Natural** `rate_month`: one row per month | – |
| PRICE_THRESHOLD | Allowed monthly increase per commodity | One fact about one commodity (Phase I alert rule) | `commodity_id` (1:0..1 with COMMODITY) | – |
| PRICE_ALERT | **Event:** a price spike found by the nightly job, and how it was handled | Facts about one alert (Phase I process) | Surrogate `alert_id` | – |
| AUDIT_LOG | **Event:** every insert, update, delete or denied attempt on price data | Append-only history. No FK on purpose: it must keep entries for deleted rows | Surrogate `audit_id` | – |

---

## 2. Columns

Null? = **No** means NOT NULL (named `nn_<table>_<column>`).

### PROVINCE
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| province_id | NUMBER(2) | No | PK `pk_province` (identity, by default) | Surrogate key. 2 digits are enough for 5 provinces; ids are assigned alphabetically (Eastern = 1) |
| province_name | VARCHAR2(40) | No | UQ `uq_province_province_name` | Official name, e.g. "Eastern Province"; unique so a province cannot be entered twice |

### DISTRICT
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| district_id | NUMBER(3) | No | PK `pk_district` (identity) | Surrogate key, alphabetical (Gatsibo = 5, Rubavu = 25) |
| district_name | VARCHAR2(40) | No | UQ `uq_district_district_name` | District name; unique across Rwanda |
| province_id | NUMBER(2) | No | FK `fk_district_province` (NO ACTION) | Every district belongs to exactly one province |

### MARKET
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| market_id | NUMBER(6) | No | PK `pk_market` | WFP's market id (up to 10542), kept so rows can be traced to the source |
| market_name | VARCHAR2(80) | No | UQ `uq_market_market_name` | Market name; all 320 names are unique. Searched case-insensitively via `idx_market_market_name_upper` |
| district_id | NUMBER(3) | **Yes** | FK `fk_market_district` (**ON DELETE SET NULL**) | District of the market. NULL means unknown (Hepfu in the raw file); nullable so SET NULL is possible |
| latitude | NUMBER(5,2) | No | CHECK `ck_market_latitude` BETWEEN -2.9 AND -1.0 | Decimal degrees, 2 decimals as in WFP data. The check keeps every market inside Rwanda |
| longitude | NUMBER(5,2) | No | CHECK `ck_market_longitude` BETWEEN 28.8 AND 31.0 | Same, for longitude |

### CATEGORY
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| category_id | NUMBER(2) | No | PK `pk_category` (identity) | Surrogate key, alphabetical (cereals and tubers = 1) |
| category_name | VARCHAR2(40) | No | UQ `uq_category_category_name` | Group name; 8 values |

### UNIT
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| unit_id | NUMBER(2) | No | PK `pk_unit` (identity) | Surrogate key (KG = 1) |
| unit_name | VARCHAR2(10) | No | UQ `uq_unit_unit_name` | KG, L, Sack or Unit |

### COMMODITY
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| commodity_id | NUMBER(6) | No | PK `pk_commodity` | WFP's commodity id (e.g. 51 = Maize) |
| commodity_name | VARCHAR2(80) | No | UQ `uq_commodity_commodity_name` | Product name; the longest is 38 characters |
| category_id | NUMBER(2) | No | FK `fk_commodity_category` (NO ACTION) | Group of the product |
| unit_id | NUMBER(2) | No | FK `fk_commodity_unit` (NO ACTION) | Each commodity is priced in exactly one unit (checked on all 157,793 rows) |

### PRICE_TYPE
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| price_type_id | NUMBER(1) | No | PK `pk_price_type` (identity) | 1 = Retail, 2 = Wholesale |
| price_type_name | VARCHAR2(10) | No | UQ `uq_price_type_price_type_name` + CHECK `ck_price_type_price_type_name` IN ('Retail','Wholesale') | Only the two price types WFP publishes |

### PRICE_FLAG
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| flag_id | NUMBER(1) | No | PK `pk_price_flag` (identity) | 1 = actual, 2 = aggregate |
| flag_name | VARCHAR2(10) | No | UQ `uq_price_flag_flag_name` + CHECK `ck_price_flag_flag_name` IN ('actual','aggregate') | "actual" = observed in the market; "aggregate" = calculated from several observations |

### PRICE_OBSERVATION (157,793 rows)
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| observation_id | NUMBER(10) | No | PK `pk_price_observation` (identity) | Surrogate key. Loaded as raw line − 1 (line 152726 → 152725); new rows continue from 157794 |
| market_id | NUMBER(6) | No | FK `fk_price_observation_market` (NO ACTION), part of UQ | Where the price was recorded |
| commodity_id | NUMBER(6) | No | FK `fk_price_observation_commodity` (NO ACTION), part of UQ | What was priced |
| price_type_id | NUMBER(1) | No | FK `fk_price_observation_price_type` (NO ACTION), part of UQ | Retail or wholesale |
| obs_month | DATE | No | part of UQ; CHECK `ck_price_observation_obs_month`: first day of the month and ≥ 2000-01-01 | The month the price belongs to. The raw file always says the 15th; storing the 1st makes month joins exact |
| price_rwf | NUMBER(12,2) | No | CHECK `ck_price_observation_price_rwf` > 0 | Price in Rwandan francs for one unit; the largest raw value is 332,333.33 |
| entered_by | VARCHAR2(128) | No | DEFAULT USER | Who entered the price (`WFP_LOAD` for the bulk load). Used by the audit trail |
| entered_at | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | When the row was entered |

Unique key `uq_price_observation_market_commodity_type_month` = (market_id, commodity_id, price_type_id, obs_month): one price per market, product, type and month (0 duplicates in the raw data).

### OBSERVATION_FLAG (164,313 rows = 157,793 + 6,520 second flags)
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| observation_id | NUMBER(10) | No | PK (part) `pk_observation_flag`; FK `fk_observation_flag_price_observation` (**ON DELETE CASCADE**) | The observation that carries the flag |
| flag_id | NUMBER(1) | No | PK (part); FK `fk_observation_flag_price_flag` (NO ACTION) | The flag |

### EXCHANGE_RATE (295 rows)
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| rate_month | DATE | No | PK `pk_exchange_rate`; CHECK `ck_exchange_rate_rate_month` = first of month | One rate per month |
| rwf_per_usd | NUMBER(10,2) | No | CHECK `ck_exchange_rate_rwf_per_usd` > 0 | Median of raw `price ÷ usdprice` for that month (e.g. 2025-01: 1,373.63). Used by `fn_price_usd` |

### PRICE_THRESHOLD (65 rows)
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| commodity_id | NUMBER(6) | No | PK `pk_price_threshold`; FK `fk_price_threshold_commodity` (**ON DELETE CASCADE**) | One threshold per commodity |
| max_increase_pct | NUMBER(5,2) | No | DEFAULT 25; CHECK `ck_price_threshold_max_increase_pct` BETWEEN 1 AND 500 | Month-on-month increase (%) that raises an alert. Staples (Maize, Beans (dry), Rice (local), Potatoes (Irish), Cassava flour) use 20 |
| updated_at | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | When the threshold was last set |

### PRICE_ALERT
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| alert_id | NUMBER(10) | No | PK `pk_price_alert` (identity) | Surrogate key |
| observation_id | NUMBER(10) | No | FK `fk_price_alert_price_observation` (NO ACTION) | The price that triggered the alert |
| previous_price_rwf | NUMBER(12,2) | No | CHECK `ck_price_alert_previous_price_rwf` > 0 | The earlier price it was compared with (prevents division by zero in % change) |
| pct_change | NUMBER(7,2) | No | NOT NULL | The increase in % |
| threshold_pct | NUMBER(5,2) | No | NOT NULL | Threshold in force at the time (the threshold may change later) |
| status | VARCHAR2(12) | No | DEFAULT 'OPEN'; CHECK `ck_price_alert_status` IN ('OPEN','CONFIRMED','FALSE_ALARM','CLOSED') | The Phase I alert life cycle |
| created_at | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | When the nightly job created it |
| reviewed_by | VARCHAR2(128) | Yes | – | Analyst who confirmed it or marked it a false alarm |
| notified_at | TIMESTAMP | Yes | – | When the district was notified |
| action_taken | VARCHAR2(400) | Yes | – | What the district did |
| closed_at | TIMESTAMP | Yes | CHECK `ck_price_alert_closed_at`: required when status = CLOSED, and not before `created_at` | Closing time; keeps the life cycle consistent |

### AUDIT_LOG
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| audit_id | NUMBER(12) | No | PK `pk_audit_log` (identity) | Surrogate key; 12 digits because the log grows fastest |
| table_name | VARCHAR2(30) | No | NOT NULL | Table that was changed |
| record_id | VARCHAR2(100) | No | NOT NULL | Key of the changed row (text, so composite keys fit) |
| action | VARCHAR2(10) | No | CHECK `ck_audit_log_action` IN ('INSERT','UPDATE','DELETE','DENIED') | What happened, including attempts blocked by the restriction rule |
| old_values | VARCHAR2(4000) | Yes | – | Values before an UPDATE or DELETE |
| new_values | VARCHAR2(4000) | Yes | – | Values after an INSERT or UPDATE |
| db_user | VARCHAR2(128) | No | DEFAULT USER | Database user who did it |
| action_time | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | When |
| reason | VARCHAR2(400) | Yes | – | Why a DENIED attempt was blocked |

---

## 3. Referential actions (delete and update rules)

| Rule | Oracle support | What happens when the parent changes | When and why to apply it |
|---|---|---|---|
| ON DELETE CASCADE | Supported | Deleting the parent row automatically deletes all its child rows in the same statement. | When the child has no meaning without its parent (a detail line, a junction row, a setting that belongs to one record), so leaving it behind would only create garbage. |
| ON DELETE SET NULL | Supported (FK column must be nullable) | Deleting the parent keeps the child rows but sets their foreign key column to NULL, so they no longer point to anything. | When the child is valuable on its own and the link is optional, so we want to keep the child and just record that the parent is now unknown. |
| NO ACTION / RESTRICT | NO ACTION is Oracle's default (no clause written). The RESTRICT keyword is not supported in Oracle; it exists in MySQL and PostgreSQL. | The delete (or a key update) of a parent that still has children is rejected with ORA-02292, and nothing changes. | When the child is important history that must never disappear by accident: the children must be handled first, on purpose. |
| ON UPDATE CASCADE | Not supported in Oracle (available in MySQL, PostgreSQL, SQL Server) | – | Not available; key updates are handled as described below. |

### Foreign-key decision table (all 11 FKs)

| Foreign key name | Child table | Parent table | Rule chosen | Why this rule |
|---|---|---|---|---|
| fk_observation_flag_price_observation | OBSERVATION_FLAG | PRICE_OBSERVATION | **ON DELETE CASCADE** | A flag row only describes one price; without the price it means nothing |
| fk_price_threshold_commodity | PRICE_THRESHOLD | COMMODITY | **ON DELETE CASCADE** | A threshold belongs to one commodity; if the commodity goes, so does its setting |
| fk_market_district | MARKET | DISTRICT | **ON DELETE SET NULL** | Markets and their price history must stay even if a district record is removed; the district becomes unknown, like Hepfu in the raw data |
| fk_district_province | DISTRICT | PROVINCE | NO ACTION | Provinces with districts must not disappear |
| fk_commodity_category | COMMODITY | CATEGORY | NO ACTION | A category in use cannot be deleted |
| fk_commodity_unit | COMMODITY | UNIT | NO ACTION | Removing a unit would leave products without a measure |
| fk_price_observation_market | PRICE_OBSERVATION | MARKET | NO ACTION | Price history must never be lost because a market is deleted |
| fk_price_observation_commodity | PRICE_OBSERVATION | COMMODITY | NO ACTION | Same: thousands of prices per commodity |
| fk_price_observation_price_type | PRICE_OBSERVATION | PRICE_TYPE | NO ACTION | Every price must keep its type |
| fk_observation_flag_price_flag | OBSERVATION_FLAG | PRICE_FLAG | NO ACTION | A flag value in use cannot be deleted |
| fk_price_alert_price_observation | PRICE_ALERT | PRICE_OBSERVATION | NO ACTION | A price that raised an alert cannot be deleted until the alert is handled, so the alert history is never lost silently |

Each rule is demonstrated in [database/tests/09_cascade_tests.sql](../../database/tests/09_cascade_tests.sql):
- **CASCADE:** deleting observation 152725 removed its 2 flags.
- **SET NULL:** deleting Rubavu left its 12 markets with `district_id` NULL and kept all 2,246 Gisenyi prices.
- **NO ACTION:** deleting Maize, Eastern Province, or a price with an alert was rejected with ORA-02292.

Every test is rolled back.

### How key updates are handled without ON UPDATE CASCADE

Every primary key here is either a surrogate id or WFP's stable id, and none of them carries meaning, so a key never needs to change: renaming something changes the name column, not the key. If a key really must change, we do it in one transaction:
1. insert the parent with the new key,
2. update the child rows to point to it,
3. delete the old parent.

No child is ever orphaned during this. Updating a parent key directly while children exist fails with ORA-02292, which protects the data. Both cases are shown in test 4 of `09_cascade_tests.sql`.

---

## 4. Indexes (all in PRICEWATCH_IDX)

| Index | Table (columns) | Why (one line) |
|---|---|---|
| idx_district_province_id | DISTRICT (province_id) | FK index: joins to PROVINCE, and no full scan or lock when a province is deleted |
| idx_market_district_id | MARKET (district_id) | FK index; also makes the SET NULL update on district delete fast |
| idx_commodity_category_id | COMMODITY (category_id) | FK index for category reports |
| idx_commodity_unit_id | COMMODITY (unit_id) | FK index |
| idx_price_observation_price_type_id | PRICE_OBSERVATION (price_type_id) | FK index on the 157,793-row table (avoids a table lock on parent delete) |
| idx_observation_flag_flag_id | OBSERVATION_FLAG (flag_id) | FK index on the second column of the junction table |
| idx_price_alert_observation_id | PRICE_ALERT (observation_id) | FK index; the analyst opens an alert's price |
| idx_price_observation_commodity_id_obs_month | PRICE_OBSERVATION (commodity_id, obs_month) | **Composite:** spike checks and dashboards read one commodity across months; also covers the commodity FK |
| idx_price_observation_obs_month | PRICE_OBSERVATION (obs_month) | The nightly job reads the latest month |
| idx_market_market_name_upper | MARKET (UPPER(market_name)) | **Function-based:** case-insensitive market search |
| idx_price_alert_status | PRICE_ALERT (status) | The analyst's screen lists OPEN alerts first |
| pk_… / uq_… (23 indexes) | one per PK and UQ | Created by the constraints; the composite UQ also covers the FK on `price_observation.market_id`, `pk_observation_flag` covers `observation_id`, and `pk_price_threshold` covers `commodity_id` |

**Execution plan, before and after** (`screenshots/p4_03_indexes_output.txt`): monthly average Maize price since 2025.
- Before: `TABLE ACCESS FULL PRICE_OBSERVATION`, cost **346**.
- After: `INDEX RANGE SCAN IDX_PRICE_OBSERVATION_COMMODITY_ID_OBS_MONTH`, cost **167**, with the sort removed (`SORT GROUP BY NOSORT`).

---

## 5. Views

| View | Type | What it is for |
|---|---|---|
| vw_price_report | Reporting, **WITH READ ONLY** (`ro_vw_price_report`) | Joins 9 tables into one readable row per price (province, district, market, category, commodity, unit, type, RWF, USD). It's read-only because reports and Power BI must never change prices through a join (ORA-42399 shown) |
| vw_monthly_commodity_summary | Summary (GROUP BY commodity, price type, month) | National markets reporting, average, minimum and maximum price per month |
| vw_district_category_summary | Summary (GROUP BY district, category) | How many observations and markets each district reports, and over which months |
| vw_retail_price_entry | Data entry, **WITH CHECK OPTION** (`ck_vw_retail_price_entry`) | The data entry officer enters retail prices only (Phase I). The check option rejects a wholesale row through this view (ORA-01402 shown) |

---

## 6. Source-to-target mapping (used by 06_clean.sql and 07_load_tables.sql)

### Price file `wfp_food_prices_rwa.csv` → STG_PRICES (all text) → tables

| Raw field | Target table.column | Conversion / rule (Phase IV) |
|---|---|---|
| date | PRICE_OBSERVATION.obs_month | `TRUNC(TO_DATE(date,'YYYY-MM-DD'),'MM')`: the 15th becomes the 1st |
| admin1 | PROVINCE.province_name | distinct values → ids 1–5 alphabetically |
| admin2 | DISTRICT.district_name | placeholder `Administrative unit not available` → `Rubavu` for Gisenyi (2,246 rows) |
| market, market_id | MARKET (via market_id) | `TO_NUMBER(market_id)` |
| latitude, longitude | MARKET.latitude/longitude (from the markets file) | `TO_NUMBER` |
| category | CATEGORY.category_name | quote-aware load keeps `"meat, fish and eggs"` |
| commodity, commodity_id | COMMODITY | `TO_NUMBER(commodity_id)`; 4 names contain commas |
| unit | UNIT.unit_name → COMMODITY.unit_id | lookup |
| priceflag | OBSERVATION_FLAG | `"actual,aggregate"` → 2 rows (6,520 rows) |
| pricetype | PRICE_TYPE → PRICE_OBSERVATION.price_type_id | lookup |
| currency | **dropped** | always `RWF` (0 exceptions) |
| price | PRICE_OBSERVATION.price_rwf | `TO_NUMBER`; must be > 0 (0 removed) |
| usdprice | **dropped** → EXCHANGE_RATE.rwf_per_usd | monthly `MEDIAN(price / usdprice)` |

### Markets file `wfp_markets_rwa.csv` → STG_MARKETS → MARKET

| Raw field | Target | Conversion / rule |
|---|---|---|
| market_id | MARKET.market_id | `TO_NUMBER` |
| market | MARKET.market_name | – |
| countryiso3 | **dropped** | always `RWA` |
| admin1 / admin2 | PROVINCE / DISTRICT → MARKET.district_id | placeholder → Rubavu (Gisenyi), NULL (Hepfu) |
| latitude / longitude | MARKET.latitude / longitude | `TO_NUMBER`; must be inside Rwanda (CHECK) |

The cleaning counts per step are in `screenshots/p4_06_clean_output.txt`, and the row counts from staging to table are in `screenshots/p4_10_validation_output.txt`.

---

## 7. Phase VI tables (weekday/holiday rule and auditing)

Created by [`plsql/triggers/01_holidays_and_audit_tables.sql`](../../plsql/triggers/01_holidays_and_audit_tables.sql). Neither table is protected by the rule: the administrator must be able to load next month's holidays on a weekday, and logging must never be blocked.

### HOLIDAYS – public holidays of the current and upcoming month
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| holiday_date | DATE | No | PK `pk_holidays`; CHECK `ck_holidays_holiday_date` (no time part) | The day on which data changes are denied; whole days only, so a date compares exactly |
| holiday_name | VARCHAR2(80) | No | NOT NULL | Shown in the denial message, e.g. "Day after New Year's Day" |

### OPERATION_AUDIT_LOG – every INSERT/UPDATE/DELETE attempt, allowed or denied
| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| audit_id | NUMBER(12) | No | PK `pk_operation_audit_log` (identity) | Order of the attempts |
| username | VARCHAR2(128) | No | DEFAULT USER | Who tried (the caller's own name, even through a procedure) |
| action_date | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | Real date and time of the attempt |
| rule_date | DATE | No | NOT NULL | The date the rule was checked against; differs from action_date only in tests that simulate a weekend or holiday |
| table_name | VARCHAR2(30) | No | NOT NULL | Table that was targeted |
| operation | VARCHAR2(10) | No | CHECK IN ('INSERT','UPDATE','DELETE') | What was tried |
| result | VARCHAR2(10) | No | CHECK IN ('ALLOWED','DENIED') | Outcome of the rule |
| message | VARCHAR2(400) | Yes | – | The message the user saw, including the reason (weekday or holiday name) |

`AUDIT_LOG` (section 2) now receives the old and new values of every kept change to PRICE_OBSERVATION from the compound trigger `trg_price_observation_compound`.
