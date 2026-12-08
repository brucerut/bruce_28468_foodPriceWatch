# Phase V – PL/SQL Design Document (`Rwanda Food Price Watch`)

- **Student:** Bruce RUTAGENGWA (ID: 28468)
- **Group:** Wednesday Grp C
- **Course:** INSY 8311 – Database Development with PL/SQL
- **PDB / Schema:** `c_28468_bruce_pricewatch_db` / `bruce_admin`

---

## 1. Business Problems Solved & Why Logic Lives in the Database
Each subprogram addresses a concrete business need in **Rwanda Food Price Watch**:

- **`fn_get_threshold_pct` (Lookup):** Looks up `price_threshold.max_increase_pct` for a given `commodity_id` (falling back to the default `25%` threshold when no commodity-specific row exists) so spike detection respects staple-specific volatility rules.
- **`fn_price_usd` (Calculation):** Converts `price_rwf` to USD using `exchange_rate.rwf_per_usd` for the corresponding `obs_month` (or nearest prior rate month if an exact month row is absent), avoiding storing a derived/rounded USD column in `price_observation`.
- **`fn_pct_change` (Calculation):** Computes the month-over-month percentage change in `price_rwf` for a given `market_id`, `commodity_id`, `price_type_id`, and `obs_month` against the prior observation month.
- **`fn_validate_observation` (Validation):** Checks whether a proposed observation has a valid positive `price_rwf` (`> 0`), non-null `obs_month`, and existing `market_id`, `commodity_id`, and `price_type_id` before insert/update.
- **`sp_record_price` (Procedure – `IN`, `OUT`, `IN OUT`):** Inserts or updates a monthly `price_observation` row after validation, returning the new/updated `observation_id` (`OUT`) and updating a running processed counter (`IN OUT`).
- **`sp_correct_observation` (Procedure – `IN`, `IN OUT`):** Corrects `price_rwf` when an analyst flags a false-alarm spike, adjusting the price and returning the previous price via an `IN OUT` parameter with full error and rollback handling.
- **`sp_resolve_alert` (Procedure – `IN`, `OUT`):** Records the District Agriculture Officer's `action_taken` and `reviewed_by` details on a `price_alert` row, moves its `status` through the Phase I life cycle (`OPEN` → `CONFIRMED` or `FALSE_ALARM` → `CLOSED`, the values allowed by `ck_price_alert_status`), sets `notified_at` when confirmed and `closed_at` when closed, and returns a status summary (`OUT`).
- **`sp_generate_alerts_bulk` (Procedure + Explicit Cursor + `BULK COLLECT` + `FORALL`):** Scans target-month observations in bulk (`LIMIT` batches) against each commodity's threshold and inserts new `price_alert` rows in a single `FORALL` statement per batch.
- **`pkg_price_watch` (Package Spec & Body):** Groups the core pricing, validation, conversion, and alert subprograms under one namespace while keeping internal helper logic (such as a private percentage-delta calculation helper) in the package body so external callers only use approved entry points.

**Why in the database rather than the application:**
1. **Single source of truth & data integrity:** Price observations, exchange rates, thresholds, and alerts live in Oracle (`157,793+` observations). Enforcing validation and threshold rules in PL/SQL guarantees every client (SQL*Plus, batch scripts, or future apps/Power BI workflows) follows identical business rules.
2. **Reduced network round-trips:** Computing month-over-month changes, looking up rates/thresholds, and running `BULK COLLECT` / `FORALL` alert generation inside Oracle avoids pulling large sets of rows over the network into application memory.

---

## 2. Resilience to Column Data Type or Size Changes
- All PL/SQL variables, parameters, cursor fields, and collection element types use **anchored declarations** (`table_name.column_name%TYPE` and `table_name%ROWTYPE`) rather than hardcoded `VARCHAR2(n)` or `NUMBER(p,s)` literals.
- If `price_observation.price_rwf` expands from `NUMBER(12,2)` to `NUMBER(14,2)` or `market.market_name` grows from `VARCHAR2(80)` to `VARCHAR2(120)`, subprograms and collections automatically adapt upon recompilation without truncation or overflow errors in variable declarations.
- Dynamic sizing or `GREATEST` / `SUBSTR` guards are used when formatting text messages so string lengths stay safe.

---

## 3. Avoiding Hardcoded / Volatile Values
Values that can change over time are stored in database tables or passed as parameters/constants rather than scattered across code:
- **Spike thresholds (`max_increase_pct`):** Read dynamically from `price_threshold` per `commodity_id` (with a single named default constant `c_default_threshold_pct := 25` only as fallback when no row exists).
- **Exchange rates (`rwf_per_usd`):** Read from `exchange_rate` by month rather than hardcoding an RWF/USD rate.
- **Alert statuses & batch sizes:** Status values (`'OPEN'`, `'CLOSED'`) are validated/controlled cleanly, and bulk fetch sizes (`p_batch_limit`) are parameterized with a sensible default (`500`).

---

## 4. Oracle Errors & User-Friendly Messages
Every procedure and function includes an `EXCEPTION` block handling both **predefined** Oracle exceptions (`NO_DATA_FOUND`, `TOO_MANY_ROWS`, `ZERO_DIVIDE`, `VALUE_ERROR`, `DUP_VAL_ON_INDEX`) and **user-defined** exceptions (`e_invalid_price`, `e_unknown_reference`, `e_missing_rate`, `e_invalid_status`, `e_null_input`):
- Internal technical details (`SQLERRM`) are either translated into plain language for users or captured cleanly without exposing raw stack dumps as unexplained failures.
- Custom business errors use `RAISE_APPLICATION_ERROR` in the `-20001` to `-20999` range with clear, actionable messages (for example, stating that `price_rwf` must be greater than `0` or that a referenced `market_id` or `commodity_id` does not exist).

---

## 5. `COMMIT` Placement Strategy
- **Default rule:** Keep `COMMIT` in the **calling program / transaction coordinator** rather than inside leaf procedures or functions.
- **Why:** Procedures like `sp_record_price`, `sp_correct_observation`, `sp_resolve_alert`, and `sp_generate_alerts_bulk` may be called individually or composed together inside a larger workflow (for example, recording a price and generating alerts for that month as one logical unit of work). If a leaf procedure committed prematurely, a later step failing in the same workflow could not roll back the earlier change cleanly.
- Where a procedure uses internal error recovery, it uses a **`SAVEPOINT`** and `ROLLBACK TO <savepoint>` so partial failures within the procedure can be undone cleanly while letting the caller control the final `COMMIT` or full `ROLLBACK`.

---

## 6. Window Functions: Business Meaning & Decisions
Each window-function query in `plsql/analytics/` answers a specific food-security and market-monitoring question:
- **Month-over-month spike tracking (`LAG`):** Shows how much a commodity's price jumped or dropped compared to the immediately preceding observation month in that market, helping analysts spot sudden shocks beyond normal seasonal drift.
- **Market price ranking (`DENSE_RANK` / `RANK`):** Ranks markets by price within a province/district and month so officers can see which markets are currently most expensive for staples like maize or beans.
- **Cumulative alert / exposure totals (`SUM() OVER`):** Tracks running totals of price alerts or spike counts over time and across districts, showing where acute price pressure is compounding.
- **Rolling moving average comparison (`AVG() OVER`):** Compares current prices against a multi-month average (`ROWS BETWEEN ... PRECEDING AND CURRENT ROW`) so analysts can distinguish a true structural spike from routine monthly fluctuations.

### What the results show (run on the real data, 8 Dec 2026)

[`run_analytics.sql`](run_analytics.sql) runs all four queries in `c_28468_bruce_pricewatch_db`. The first 12 rows of each are in [`screenshots/p5_07_analytics_output.txt`](../screenshots/p5_07_analytics_output.txt). The alerts were created by [`run_alert_job_2026.sql`](run_alert_job_2026.sql): **198 alerts** for Jan–Aug 2026 (see [`p5_06_alert_job_output.txt`](../screenshots/p5_06_alert_job_output.txt)).

| Query | What the result tells us | Decision it supports |
|---|---|---|
| Q1 `LAG` | In July 2026, Cassava in Kabeza (Kirehe) doubled from 500 to 1,000 RWF/kg, Potatoes in Kivuruga (Karongi) doubled from 200 to 400, and Fish (dry) in Gasarenda rose 97 %. All are far above their 25 % threshold | Send the district officers of Kirehe, Karongi and Nyamagabe to verify these markets first |
| Q2 `RANK` / `DENSE_RANK` | In August 2026, Kirehe and Gatsibo refugee-camp markets (Mahama, Nyabiheke) rank 1st in Eastern Province for beans, rice and maize | Target food assistance at camp markets, where the poorest buyers pay the highest prices |
| Q3 `SUM() OVER` | Kirehe has the most alerts by July 2026 (61 running total), then Karongi (55) and Nyamagabe (34); Nyamagabe's June spikes averaged +193 % | Kirehe's pressure keeps building month after month, so it needs a structural response, not one-off checks |
| Q4 `AVG() OVER` | In August 2026, cooking oil in Kigeme (Camp) is 176 RWF above its 3-month average, and Beans (dry) in Kabeza is 113 RWF above it, so these are sustained rises, not one-month bounces | Treat sustained rises (above the 3-month average) as real trends; ignore one-month bounces |

---

## 7. Proving Zero Compilation Errors
[`run_phase5.sql`](run_phase5.sql) compiles all ten objects in order in `c_28468_bruce_pricewatch_db` as `bruce_admin`, runs `SHOW ERRORS` after each one, and saves the result in [`screenshots/p5_01_compile_output.txt`](../screenshots/p5_01_compile_output.txt): 10 objects VALID, `USER_ERRORS` "no rows selected". It runs these two checks:
- `SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('PROCEDURE', 'FUNCTION', 'PACKAGE', 'PACKAGE BODY') ORDER BY object_type, object_name;` (confirming `status = 'VALID'` for every object).
- `SELECT name, type, line, position, text FROM user_errors ORDER BY name, type, sequence;` (confirming zero rows / no compilation errors).

---

## 8. Naming Conventions & Why They Matter
- **Procedures:** `sp_<verb>_<noun>` (e.g., `sp_record_price`)
- **Functions:** `fn_<verb>_<noun>` (e.g., `fn_pct_change`)
- **Packages:** `pkg_<domain>` (e.g., `pkg_price_watch`)
- **Cursors:** `c_<purpose>` (e.g., `c_spikes`)
- **Exceptions:** `e_<condition>` (e.g., `e_invalid_price`)
- **Parameters:** `p_<name>` (`IN`), `o_<name>` (`OUT`), `io_<name>` (`IN OUT`)
- **Local variables & constants:** `v_<name>` for variables, `c_<name>` for constants, `t_<name>` for collection/record types

**Why conventions matter:** Consistent prefixes make code immediately readable, prevent accidental shadowing between PL/SQL variables and table column names in SQL statements, and make team/instructor review and maintenance much faster.
