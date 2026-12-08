# Rwanda Food Price Watch

| | |
|---|---|
| **Student** | Bruce RUTAGENGWA |
| **Student ID** | 28468 |
| **Group** | Wednesday Grp C |
| **Course** | INSY 8311 – Database Development with PL/SQL |
| **Instructor** | Eric Maniraguha |
| **Pluggable database** | `C_28468_BRUCE_PRICEWATCH_DB` (Oracle Database 21c XE), admin user `BRUCE_ADMIN` |
| **Repository** | [github.com/brucerut/bruce_28468_foodPriceWatch](https://github.com/brucerut/bruce_28468_foodPriceWatch) |

## Problem statement
Food prices in Rwandan markets change sharply between seasons and between districts. WFP publishes
monthly price data, but only as one flat file. Cooperatives, local authorities and households cannot
easily see when a staple such as beans or maize suddenly becomes expensive in their market. Price
spikes are noticed late, so there is no early warning.

## Objectives
**Main objective:** Build an Oracle database with PL/SQL that stores Rwandan market food prices in
normalized form and automatically detects and reports abnormal price increases.

**Specific objectives:**
1. Normalize the WFP price file to 3NF (province, district, market, commodity, price observation).
2. Load and validate more than 150,000 real price records using PL/SQL.
3. Detect month-over-month price spikes per market and commodity with functions, cursors and triggers.
4. Audit every change to price data and enforce a restriction rule on data entry.
5. Show prices and alerts on a live Power BI dashboard connected to Oracle.

## Data source
WFP – World Food Programme (2026). *Rwanda – Food Prices* [Data set]. Humanitarian Data Exchange.
https://data.humdata.org/dataset/wfp-food-prices-for-rwanda. Licence: CC BY-IGO. Size: 157,793 monthly prices (20.6 MB CSV, Jan 2000 – Aug 2026) and 320 markets (18 KB). See the [dataset card](data/dataset_card.md).

## Innovation
**Option:** Analytics dashboard · **Tool:** Power BI Desktop 2.160 (November 2026), connected to the PDB · **Folder:** [innovation/](innovation/)

The dashboard has two pages. **Food prices** shows the number of prices, markets, the average price and alerts, the average price per year and per district, and a commodity filter. **Alerts and security** shows alerts per commodity and every data-change attempt (allowed or denied) per user, from the Phase VI audit log. Power BI logs in as `BI_READER`, a user that can only `SELECT` from three read-only views, so it cannot change data or get around the PL/SQL rules. Live proof: a denied attempt in Oracle followed by **Refresh** in Power BI raises *Denied Attempts* from 13 to 14 ([screenshots](innovation/screenshots/)).

**What changed from the Phase 0 plan, and why:**
- **No market map.** Power BI's map visuals are switched off in its security settings on this computer, so the map became a bar chart of average price per district.
- **No nightly `DBMS_SCHEDULER` job.** Alerts are created by `sp_generate_alerts_bulk` (Phase V), run for 2026 by `plsql/run_alert_job_2026.sql`. A scheduled job is listed under future work.
- **Import instead of DirectQuery.** DirectQuery to Oracle failed in Power BI's engine on this machine, so the model uses Import. **Refresh** reads the PDB again, so the data is still live.

## Planned tables (Phase 0)
| Table | Purpose |
|---|---|
| `PROVINCE` | 5 provinces (admin1) |
| `DISTRICT` | 30 districts (admin2), FK → PROVINCE |
| `MARKET` | 109 markets with latitude/longitude, FK → DISTRICT |
| `CATEGORY` | Commodity categories (cereals and tubers, pulses and nuts, …) |
| `COMMODITY` | 65 commodities, FK → CATEGORY |
| `UNIT` | Units of measure (KG, L, …) |
| `PRICE_OBSERVATION` | One price per market, commodity, unit, price type and month |
| `EXCHANGE_RATE` | RWF per USD per month (removes the derived `usdprice` column) |
| `PRICE_THRESHOLD` | Allowed % increase per commodity before an alert |
| `PRICE_ALERT` | Generated spike alerts and their status |
| `AUDIT_LOG` | Who changed what and when, including denied attempts |

## Planned PL/SQL features (Phase 0)
- **Procedure** `record_price`: inserts one observation and raises `e_invalid_price` if the price is ≤ 0 or the market is unknown.
- **Function** `fn_pct_change`: returns the % change from the previous month for a market and commodity.
- **Function** `fn_price_usd`: converts RWF to USD using `EXCHANGE_RATE`.
- **Cursor** in `generate_alerts`: loops over the latest month's observations and inserts a `PRICE_ALERT` when the change exceeds `PRICE_THRESHOLD`.
- **Package** `pkg_price_watch`: groups the procedures and functions above.
- **Trigger** `trg_price_audit`: writes every INSERT/UPDATE/DELETE on `PRICE_OBSERVATION` to `AUDIT_LOG`.
- **Trigger** for the restriction rule (defined in Phase VI): blocks data entry outside the allowed days and logs the denied attempt.
- **Analytic SQL** (`LAG`, `AVG OVER`): computes trends for the dashboard.

## Phase I – Business Process Modeling

**Selected process:** monthly market price collection, validation and price-spike alert handling.
On the 15th of each month an enumerator records market prices and hands the sheet to a data entry
officer, who enters each price through `record_price`. Oracle enforces the restriction rule, validates
the price, stores it in `PRICE_OBSERVATION` and audits it. A nightly `DBMS_SCHEDULER` job compares each
price with the previous month and creates a `PRICE_ALERT` when the increase is above the commodity's
threshold. A food security analyst reviews the alert on the Power BI dashboard. A false alarm leads to a
price correction. A genuine spike goes to the district agriculture officer, whose action is recorded
before the alert is closed and later archived.

| | |
|---|---|
| **Actors (swimlanes)** | Market Price Enumerator · Data Entry Officer · Price Watch System (Oracle + PL/SQL) · Food Security Analyst · District Agriculture Officer |
| **Notation** | BPMN 2.0 with swimlanes; tasks coloured by data activity (Create / Retrieve / Update / Delete-Archive) |
| **Modeling tool** | draw.io (diagrams.net) |
| **Published diagram** | [Open the diagram in draw.io](https://viewer.diagrams.net/?highlight=0000ff&nav=1&title=business_process_diagram.drawio#Uhttps%3A%2F%2Fraw.githubusercontent.com%2Fbrucerut%2Fbruce_28468_foodPriceWatch%2Fmain%2Fdocs%2Fbusiness_process%2Fbusiness_process_diagram.drawio) |
| **Diagram (PDF)** | [docs/business_process/business_process_diagram.pdf](docs/business_process/business_process_diagram.pdf) |
| **Editable source** | [docs/business_process/business_process_diagram.drawio](docs/business_process/business_process_diagram.drawio) |
| **Explanation** | [docs/business_process/business_process_explanation.pdf](docs/business_process/business_process_explanation.pdf) |

## Phase II – Data Sourcing, Normalization and Logical Design

The raw WFP files are kept unedited in `data/raw/` (157,793 price rows and 320 markets, with SHA-256
checksums in the dataset card). A full quality check found 0 missing values, 0 duplicates and 0
invalid dates, plus 15 issues that are counted but left unfixed until Phase IV. The main ones:
6,520 non-atomic `actual,aggregate` flags, 2,246 rows with a placeholder district (Gisenyi), a
constant `currency` column, and a derived, rounded `usdprice`.

Normalizing UNF → 1NF → 2NF → 3NF with real rows gives **14 tables**: 11 hold the data from the raw
files and 3 support the PL/SQL rules. A junction table, OBSERVATION_FLAG, resolves the many-to-many
relationship between prices and flags.

| Deliverable | File |
|---|---|
| Dataset card (source, licence, size, record meaning, quality counts) | [data/dataset_card.md](data/dataset_card.md) |
| Raw data (never edited) | [data/raw/](data/raw/) |
| Normalization, step by step, with a traced record | [docs/design/normalization.md](docs/design/normalization.md) |
| Logical ERD, crow's-foot ([editable source](docs/design/erd_phase2_logical.drawio)) | [docs/design/erd_phase2_logical.png](docs/design/erd_phase2_logical.png) |
| Data dictionary + source-to-target mapping | [docs/design/data_dictionary.md](docs/design/data_dictionary.md) |

![Logical ERD (Phase II)](docs/design/erd_phase2_logical.png)

## Phase III – Database (PDB) Creation

Built on Oracle Database 21c Express Edition (CDB `XE`) on my local machine.

| Item | Value |
|---|---|
| Pluggable database | `c_28468_bruce_pricewatch_db` (27 characters; "foodpricewatch" shortened to "pricewatch" to stay within 30). Open READ WRITE, state saved |
| Admin user | `bruce_admin` with the DBA role (password chosen at install time, never stored in this repository) |
| Data tablespace | `pricewatch_data`: 100M, AUTOEXTEND ON NEXT 10M MAXSIZE 1G (user default) |
| Index tablespace | `pricewatch_idx`: 50M, AUTOEXTEND ON NEXT 10M MAXSIZE 500M |
| Temporary tablespace | `pricewatch_temp`: 50M, AUTOEXTEND ON NEXT 10M MAXSIZE 500M (user temporary) |
| Quota | UNLIMITED on `pricewatch_data` and `pricewatch_idx` |
| Archive log mode | ARCHIVELOG (enabled on the local install only; it is a CDB-wide setting, see `04_archive_log.sql`) |
| EM Express | https://localhost:5568/em (55 + last two digits of 28468) |

Run the scripts in order from the repository root:

```
sqlplus /nolog @database/setup/01_create_pdb.sql    -- SYSDBA: create, open, save state
sqlplus /nolog @database/setup/02_create_user.sql   -- SYSDBA: DBA role, EM port, test login
sqlplus /nolog @database/setup/03_tablespaces.sql   -- bruce_admin: tablespaces, defaults, quotas
sqlplus /nolog @database/setup/04_archive_log.sql   -- SYSDBA: show mode; enable ARCHIVELOG (local only)
sqlplus /nolog @database/setup/05_verify.sql        -- bruce_admin: verification queries
```

Each script spools its output to [screenshots/](screenshots/). EM Express screenshots are in the same folder.

## Phase IV – Tables, Data Loading and Validation

The 14 tables are built in `c_28468_bruce_pricewatch_db`: data in `PRICEWATCH_DATA`, indexes in
`PRICEWATCH_IDX`. All 157,793 WFP prices are loaded from the raw file through a text-only staging
table, cleaned, and moved into the tables parent-first with every constraint enabled.

| Result | Value |
|---|---|
| Rows loaded | PRICE_OBSERVATION 157,793 · OBSERVATION_FLAG 164,313 · MARKET 320 · EXCHANGE_RATE 295 · COMMODITY 65 · PRICE_THRESHOLD 65 · DISTRICT 30 · CATEGORY 8 · PROVINCE 5 · UNIT 4 · PRICE_TYPE 2 · PRICE_FLAG 2 |
| Constraints | 96 named table constraints (14 PK, 9 UQ, 11 FK, 13 CHECK, 49 NOT NULL), all ENABLED and VALIDATED; no `SYS_C` names |
| Delete rules | 2 × ON DELETE CASCADE, 1 × ON DELETE SET NULL, 8 × NO ACTION, each one demonstrated |
| Indexes | 11 `idx_` indexes (every FK covered, 1 composite, 1 function-based) + 23 PK/UQ indexes. Example plan: full scan cost 346 → index range scan cost 167 |
| Views | `vw_price_report` (READ ONLY) · `vw_monthly_commodity_summary` · `vw_district_category_summary` · `vw_retail_price_entry` (CHECK OPTION) |
| Validation | Staging and table counts match (every difference explained), 0 orphans on all 11 FKs, price totals identical (260,483,512 RWF) |

| Deliverable | Files |
|---|---|
| Final ERD | [docs/design/erd.png](docs/design/erd.png) ([draw.io source](docs/design/erd.drawio)) |
| Data dictionary, table justifications, FK decision table | [docs/design/data_dictionary.md](docs/design/data_dictionary.md) |
| DDL | [database/ddl/](database/ddl/): `01_create_tables.sql`, `02_constraints.sql`, `03_indexes.sql`, `04_views.sql` |
| DML | [database/dml/](database/dml/): `05_staging_load.sql` (+ SQL\*Loader `stg_prices.ctl`, `stg_markets.ctl`), `06_clean.sql`, `07_load_tables.sql` |
| Tests | [database/tests/](database/tests/): `08_constraint_tests.sql`, `09_cascade_tests.sql`, `10_validation.sql` |
| Test queries | [queries/test_queries.sql](queries/test_queries.sql) (joins, GROUP BY, subqueries, views) |
| Results | [screenshots/](screenshots/): `p4_*_output.txt` for every script, plus the SQL\*Loader logs |

Run order (from the repository root, as `bruce_admin`). The indexes and views are created after the
load, so the before/after execution plan uses the real data:

```
sqlplus /nolog @database/ddl/01_create_tables.sql
sqlplus /nolog @database/ddl/02_constraints.sql
sqlplus /nolog @database/dml/05_staging_load.sql
sqlplus /nolog @database/dml/06_clean.sql
sqlplus /nolog @database/dml/07_load_tables.sql
sqlplus /nolog @database/ddl/03_indexes.sql
sqlplus /nolog @database/ddl/04_views.sql
sqlplus /nolog @database/tests/08_constraint_tests.sql
sqlplus /nolog @database/tests/09_cascade_tests.sql
sqlplus /nolog @database/tests/10_validation.sql
sqlplus /nolog @queries/test_queries.sql

```
![Final ERD](docs/design/erd.png)
## Phase V – PL/SQL Development

All objects are compiled and tested in **`c_28468_bruce_pricewatch_db`** on the real 157,793 prices.

| Component | What it does |
|---|---|
| **Functions (4)** | `fn_get_threshold_pct` (lookup), `fn_price_usd` and `fn_pct_change` (calculation), `fn_validate_observation` (validation) |
| **Procedures (4)** | `sp_record_price` (IN, OUT, IN OUT), `sp_correct_observation` (IN OUT), `sp_resolve_alert` (OPEN → CONFIRMED/FALSE_ALARM → CLOSED), `sp_generate_alerts_bulk` (explicit cursor + `BULK COLLECT … LIMIT` + `FORALL`) |
| **Package** | `pkg_price_watch`: public interface plus the private helper `priv_compute_pct_delta` |
| **Window functions (4)** | `LAG` spikes, `RANK`/`DENSE_RANK` market ranking, cumulative `SUM() OVER` alerts, rolling `AVG() OVER`, each with its business question and explained result |
| **Exceptions and transactions** | Predefined and user-defined exceptions with plain-language `ORA-200xx` messages; `SAVEPOINT` in every procedure; the caller decides `COMMIT`/`ROLLBACK` |

| Evidence | Result |
|---|---|
| Compilation ([`run_phase5.sql`](plsql/run_phase5.sql) → [`p5_01_compile_output.txt`](screenshots/p5_01_compile_output.txt)) | 10 objects VALID, `USER_ERRORS` empty |
| Tests: normal, edge and invalid inputs ([`tests/`](tests/)) | functions **22/22**, procedures **27/27**, package and bulk **9/9**, rollback proof **3/3** PASS (expected vs. actual in each `*_results.md`) |
| Alert job ([`run_alert_job_2026.sql`](plsql/run_alert_job_2026.sql)) | **198 alerts** for Jan–Aug 2026 kept |
| Analytics ([`run_analytics.sql`](plsql/run_analytics.sql) → [`p5_07_analytics_output.txt`](screenshots/p5_07_analytics_output.txt)) | results explained in [plsql/README.md](plsql/README.md#what-the-results-show-run-on-the-real-data-8-dec-2026) |
| Design answers (8 questions) | [plsql/README.md](plsql/README.md) |

## Phase VI – Advanced Programming and Auditing

**Rule:** nobody may INSERT, UPDATE or DELETE on weekdays (Monday–Friday) or on a public holiday (table `HOLIDAYS`, current and upcoming month). Every attempt, allowed or denied, is logged.

| Part | Objects ([`plsql/triggers/`](plsql/triggers/), built by [`run_phase6.sql`](plsql/run_phase6.sql)) |
|---|---|
| Tables | `HOLIDAYS`, `OPERATION_AUDIT_LOG` (user, date and time, table, operation, ALLOWED/DENIED, message) |
| Rule function | `fn_rule_reason`, `fn_is_operation_allowed`, view `vw_upcoming_month_holidays`; `pkg_rule_clock` for testing weekends and holidays on a weekday (owner only) |
| Logging | `sp_log_attempt`: autonomous transaction, so a denied attempt stays in the log after the change is cancelled |
| Triggers | 12 simple statement-level triggers (one per data table) and 1 compound trigger on `PRICE_OBSERVATION` (rule once per statement, price history to `AUDIT_LOG` with `FORALL`) |
| Security | Roles `PW_CLERK_ROLE` / `PW_ANALYST_ROLE` (least privilege); `fn_search_market_prices` uses a bind variable plus a whitelist against SQL injection |

| Required test | Result (in [`p6_02_tests_output.txt`](screenshots/p6_02_tests_output.txt)) |
|---|---|
| INSERT, UPDATE, DELETE on a weekday denied | PASS: `ORA-20100 … cannot be changed on weekdays` |
| INSERT on a weekend allowed / on a holiday denied | PASS / PASS (Saturday 12 Dec 2026, and Saturday 2 Jan 2027, Day after New Year) |
| Every attempt logged with the user's name | PASS, including `PW_CLERK` |
| User without privileges blocked | PASS: `ORA-00942` (clerk), `ORA-01031` (analyst), clerk cannot move the rule clock |
| SQL injection fails | PASS: `' OR '1'='1` returns 0 rows (the same text concatenated would return 157,793) |
| TKPROF, two transactions | [`trace/tx1_row_by_row.prf`](trace/tx1_row_by_row.prf) vs [`trace/tx2_set_based.prf`](trace/tx2_set_based.prf): 511 vs 9 recursive executions, 0.19 s vs 0.01 s |

SQL Developer screenshots (project PDB): [objects VALID](screenshots/p5_sqldev_01_objects_valid.jpg), [functions and procedures](screenshots/p5_sqldev_02_functions_procedures.jpg), [weekday denied + audit](screenshots/p6_sqldev_03_weekday_denied_audit.jpg), [weekend allowed / holiday denied](screenshots/p6_sqldev_04_weekend_holiday.jpg), [access control and SQL injection](screenshots/p6_sqldev_05_access_injection.jpg), [PW_CLERK denied in audit log](screenshots/p6_sqldev_06_clerk_denied_audit.jpg).

Report with answers to all 8 questions: [docs/phase6_report.pdf](docs/phase6_report.pdf) (source: [docs/phase6_report.html](docs/phase6_report.html)). Audit log queries: [queries/03_audit_log_queries.sql](queries/03_audit_log_queries.sql).

## Phase VII – Innovation, Data Pipeline and Security

### Data pipeline

![Data pipeline](docs/pipeline/data_pipeline.png)

Editable source: [docs/pipeline/data_pipeline.drawio](docs/pipeline/data_pipeline.drawio) (open it in draw.io / diagrams.net).

| # | Stage | What happens |
|---|---|---|
| 1 | Data source (Phase 0, II) | WFP Rwanda food prices from HDX (CC BY-IGO): 157,793 prices and 320 markets, kept unedited in `data/raw/` with SHA-256 checksums |
| 2 | Quality check and design (II) | 15 issues counted in the dataset card; UNF → 3NF gives 14 tables; ERD and data dictionary |
| 3 | Database (III) | PDB `C_28468_BRUCE_PRICEWATCH_DB`, admin `BRUCE_ADMIN`, tablespaces `PRICEWATCH_DATA` / `PRICEWATCH_IDX` / `PRICEWATCH_TEMP`, ARCHIVELOG |
| 4 | Cleaning and loading (IV) | SQL\*Loader into text-only staging tables, 8 cleaning steps, then the 3NF tables with every constraint on |
| 5 | Business logic (V) | 4 functions, 4 procedures, `pkg_price_watch`, bulk cursors, window functions → 198 alerts for 2026 |
| 6 | Rules, security, auditing (VI) | 13 triggers enforce the weekday/holiday rule; every attempt goes to `OPERATION_AUDIT_LOG`; roles; bind variables |
| 7 | Innovation (VII) | Power BI connects as read-only `BI_READER` and reads `VW_BI_PRICES`, `VW_BI_ALERTS`, `VW_BI_AUDIT` |
| 8 | Final results (VII) | Price trends per food and district, alerts per commodity, denied attempts per user: the analyst sees where to act |

### Security, in one place

| What | How it is enforced | Where to see it |
|---|---|---|
| Rule enforcement | 12 statement-level triggers + 1 compound trigger call `fn_rule_reason`; a weekday or holiday change fails with `ORA-20100` and a clear message | `plsql/triggers/03`–`04`; [p6_sqldev_03](screenshots/p6_sqldev_03_weekday_denied_audit.jpg) |
| Auditing | `sp_log_attempt` is an autonomous transaction, so the DENIED row stays after the change is rolled back (user, date, table, operation, result) | [p6_sqldev_06](screenshots/p6_sqldev_06_clerk_denied_audit.jpg) |
| Access control | Roles `PW_CLERK_ROLE`, `PW_ANALYST_ROLE`, `PW_BI_ROLE`; no user except the owner has INSERT/UPDATE/DELETE on any table | [p6_sqldev_05](screenshots/p6_sqldev_05_access_injection.jpg) |
| SQL injection | `fn_search_market_prices` uses a bind variable for the value and a whitelist + `DBMS_ASSERT` for the sort column | [p6_sqldev_05](screenshots/p6_sqldev_05_access_injection.jpg) |
| Innovation security | Power BI uses `BI_READER`: SELECT on 3 read-only views only (`ORA-00942`, `ORA-01031`, `PLS-00201` for everything else); no password in the `.pbix` or the repository | [p7_01_bi_reader_output.txt](screenshots/p7_01_bi_reader_output.txt) |

### Challenges and how I solved them

| Challenge | Solution |
|---|---|
| **Data quality:** 6,520 flags held two values, 2,246 rows had a placeholder district, and the USD price was rounded and derived | Split the flags into a junction table, set Gisenyi to Rubavu district, dropped `usdprice` and stored one exchange rate per month |
| **Loading:** commas inside quoted values (e.g. `"Rice (imported, Tanzanian)"`) broke a simple split | Loaded with SQL\*Loader and `OPTIONALLY ENCLOSED BY '"'` into text-only staging tables, then converted the types in SQL |
| **Wrong database:** my first Phase V/VI work was done in the default XEPDB1 on a small test table | Rebuilt and retested everything in my own PDB on the real 157,793 prices |
| **The rule blocked my own scripts:** after Phase VI, every weekday data change is denied, including test scripts | Added `pkg_rule_clock`, a session-only test date that only the owner can set, to test weekend and holiday behaviour on a weekday |
| **TKPROF** hid the trigger's SQL in the second trace | Ran each traced transaction in a new session |
| **Power BI:** DirectQuery to Oracle failed, and map visuals are switched off | Used Import mode with Refresh, and a bar chart per district instead of a map |

### Future work

- **Scheduled alerts:** a `DBMS_SCHEDULER` job that runs `sp_generate_alerts_bulk` each month and emails the analyst, so nobody has to start it by hand.
- **Automatic holidays:** load each year's public holidays with a job instead of inserting them by hand.
- **Data-entry screen** (e.g. Oracle APEX) that sends a whole market sheet to one procedure call; TKPROF showed that one set-based statement is far cheaper than one call per price.
- **Map of markets** once map visuals are allowed, and a DirectQuery or Power BI gateway refresh so the dashboard updates on its own.
- **Forecasts:** predict next month's price per commodity so the alert comes before the spike, not after it.

## How to run everything, in order

Run each script from the repository root with `sqlplus /nolog @<script>`. Each script asks for the `bruce_admin` password; the Phase VI scripts also ask for the test users' password. No password is stored in this repository.

1. **Phase III – PDB:** `database/setup/01_create_pdb.sql` … `05_verify.sql`
2. **Phase IV – tables and data:** `database/ddl/01_create_tables.sql`, `02_constraints.sql`, `database/dml/05_staging_load.sql`, `06_clean.sql`, `07_load_tables.sql`, `database/ddl/03_indexes.sql`, `04_views.sql`, `database/tests/08_constraint_tests.sql`, `09_cascade_tests.sql`, `10_validation.sql`, `queries/test_queries.sql`
3. **Phase V – PL/SQL:** `plsql/run_phase5.sql`, `tests/01_test_functions.sql` … `04_test_rollback_proof.sql`, `plsql/run_alert_job_2026.sql`, `plsql/run_analytics.sql`
4. **Phase VI – rule, triggers, security:** `plsql/run_phase6.sql`, `queries/02_phase6_tests.sql`, `queries/01_traced_transactions.sql`, `queries/03_audit_log_queries.sql`
5. **Phase VII – innovation:** `innovation/sql/01_bi_reader_and_views.sql` (asks for a password for `bi_reader`), then open `innovation/powerbi/FoodPriceWatch_Dashboard.pbix` in Power BI Desktop, sign in as `bi_reader` with **Database** credentials and press **Refresh**. Live demo: `innovation/sql/02_live_demo_denied_attempt.sql`, then **Refresh** again. Details: [innovation/README.md](innovation/README.md)
6. **Final live demo (Task 6, steps 2–4):** `queries/04_final_demo.sql` shows the PDB name, runs `fn_pct_change`, `fn_price_usd` and `sp_record_price` (on a test Saturday, then rolled back), and a denied INSERT with its audit row.

Once Phase VI is installed, the triggers block every data change on weekdays and holidays, including the Phase IV/V scripts that change data (as the rule requires). Run those before step 4, or on a weekend.

## Repository structure
```text
data/raw/                 raw WFP CSV files, exactly as downloaded
data/dataset_card.md      source, licence, size and data quality report
docs/design/              Phase II normalization; Phase IV final ERD and data dictionary
docs/phase6_report.pdf    Phase VI report (rule, auditing, TKPROF, security, feedback)
database/setup/           Phase III SQL scripts 01-05 (PDB, user, tablespaces, archive log, verify)
database/ddl/             Phase IV tables, constraints, indexes, views
database/dml/             Phase IV staging load (SQL*Loader), cleaning, loading
database/tests/           Phase IV constraint, delete-rule and validation tests
plsql/                    Phase V functions, procedures, package, analytics, runners, design answers
plsql/triggers/           Phase VI holidays, audit log, rule function, triggers, safe search, access control
tests/                    Phase V test scripts and recorded results (expected vs. actual)
queries/                  Phase IV test queries; Phase VI traces, tests and audit log queries; Phase VII demo
trace/                    Phase VI TKPROF output for the two traced transactions
screenshots/              output of every script (p4_*, p5_*, p6_*, p7_* = phase) and EM Express screenshots
docs/research/            research_log.md
docs/proposal/            proposal (max 2 pages)
docs/pipeline/            Phase VII data pipeline (PNG + draw.io source)
docs/presentation/        Phase 0 slides and the final presentation
innovation/               Phase VII Power BI dashboard: README, SQL setup, .pbix, screenshots
docs/business_process/    Phase I diagram (PDF + draw.io source) and explanation
```

## References
1. Cuesta, J., Htenas, A., & Tiwari, S. (2014). Monitoring global and national food price crises. *Food Policy, 49*, 84–94. https://doi.org/10.1016/j.foodpol.2014.06.001
2. Habyarimana, J. B., Munyemana, E., & Impeta, F. B. (2014). Food prices volatility in Rwanda: A VAR model. *World Journal of Agricultural Research, 2*(6), 296–302. https://doi.org/10.12691/wjar-2-6-9
3. Oracle. (n.d.). DBMS_SCHEDULER. In *Oracle Database PL/SQL packages and types reference* (19c). https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SCHEDULER.html
4. Warner, J., Benimana, G. U., Mugabo, S., Niyonsingiza, J., Mukangabo, E., & Ingabire, C. (2024). *Rwandan maize market price dynamics: Structure, trends and policy implications* [Policy brief No. 15]. International Food Policy Research Institute. https://hdl.handle.net/10568/152398
5. Microsoft. (2026). *Connect to an Oracle database with Power BI Desktop*. Microsoft Learn. https://learn.microsoft.com/en-us/power-bi/connect-data/desktop-connect-oracle-database
6. Oracle. (2021). *Oracle Database PL/SQL language reference* (21c). https://docs.oracle.com/en/database/oracle/oracle-database/21/lnpls/
7. World Food Programme. (n.d.). *HungerMap LIVE*. https://hungermap.wfp.org
8. World Food Programme. (2026). *Rwanda – Food prices* [Data set]. Humanitarian Data Exchange. https://data.humdata.org/dataset/wfp-food-prices-for-rwanda

Key findings and the gap each source shows: [docs/research/research_log.md](docs/research/research_log.md).
