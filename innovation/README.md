# Innovation – Live Power BI dashboard on the project PDB

**Option:** Analytics dashboard (the option named in Phase 0) · **Tool:** Power BI Desktop, version 2.160.1151.0 (November 2026) · **Database:** `C_28468_BRUCE_PRICEWATCH_DB` (Oracle 21c XE)

## What it does

The dashboard lets a food security analyst see the data without writing SQL. It reads the real tables of the project PDB through three read-only views.

| Page | What the user sees | Business question it answers |
|---|---|---|
| **Food prices** | Number of prices, markets, average price (RWF) and alerts; average price per year (line); average price per district (bars); commodity filter | Is the price of a food going up, and in which districts is it most expensive? |
| **Alerts and security** | Alerts per commodity (bars); denied attempts, allowed changes and alerts (cards); every data-change attempt per user, table, operation and result (table) | Which foods cause the most price-spike alerts? Who tried to change data when the rule did not allow it? |

Example reading (8 Dec 2026): for **Beans (dry)** there are about 7,000 prices from 108 markets, the average price is 452 RWF, and Karongi is the most expensive district. Irish potatoes have the most alerts (31).

## How it is connected, and why it is safe

```text
Power BI Desktop ──(Oracle connector, Import mode)──► localhost:1521/c_28468_bruce_pricewatch_db
   logs in as BI_READER (role PW_BI_ROLE)
   can SELECT only: VW_BI_PRICES · VW_BI_ALERTS · VW_BI_AUDIT  (all WITH READ ONLY)
```

- **Least privilege.** `BI_READER` has `CREATE SESSION` and `SELECT` on the 3 views, nothing else. In the Navigator it sees only those 3 views. The script proves it: reading the base table gives `ORA-00942`, deleting through a view gives `ORA-01031`, and calling a procedure gives `PLS-00201` ([`screenshots/p7_01_bi_reader_output.txt`](../screenshots/p7_01_bi_reader_output.txt)).
- **Rules stay in PL/SQL.** The dashboard only reads. Every change to the data still goes through the Phase V procedures and the Phase VI triggers, so the dashboard cannot bypass the weekday and holiday rule. It can only show what the rule let in, and every attempt the rule denied.
- **No secrets in the repository.** The `.pbix` file stores the server and view names, not the password. Power BI keeps the password in the user's own Windows profile. The setup script asks for the passwords when it runs.
- **Why Import and not DirectQuery.** DirectQuery to Oracle failed in Power BI's engine on this machine ("could not connect to the DirectQuery data source"), so the model uses Import. The connection is still live: **Refresh** reads the PDB again. The demo below shows this.

## How to run it

1. Install Power BI Desktop (free, Microsoft Store or microsoft.com/power-bi/desktop). Oracle Database 21c XE on the same computer already provides the Oracle driver (ODP.NET) that Power BI uses.
2. In the repository root, create the views, role and user (Phase VI must already be installed):
   ```
   sqlplus /nolog @innovation/sql/01_bi_reader_and_views.sql
   ```
   It asks for the `bruce_admin` password and a new password for `bi_reader`, for example `<your_password>`.
3. Open [`powerbi/FoodPriceWatch_Dashboard.pbix`](powerbi/FoodPriceWatch_Dashboard.pbix). When asked, choose **Database** credentials: user `bi_reader`, password `<your_password>`. Then press **Refresh**.
   - To build the connection from scratch: **Get data → Oracle database**, server `localhost:1521/c_28468_bruce_pricewatch_db`, mode **Import**, credentials **Database**, then select `BRUCE_ADMIN` → the 3 `VW_BI_` views → **Load**.

## Live demonstration (used in the presentation)

1. Open the **Alerts and security** page and read *Denied Attempts* (13 before the demo).
2. On a weekday, run `sqlplus /nolog @innovation/sql/02_live_demo_denied_attempt.sql`. The clerk `PW_CLERK` tries to record a price; the Phase VI trigger denies it with `ORA-20100` and writes the attempt to the audit log.
3. Press **Refresh** in Power BI. *Denied Attempts* goes from 13 to 14, and the `PW_CLERK` row goes from 2 to 3.

On a weekend the rule allows the clerk's insert, so the script rolls it back and nothing is denied. Run `queries/04_final_demo.sql` instead: its step 4 checks the rule against next Monday (an owner-only, session-only test date), the insert is denied, and *Denied Attempts* goes up by 1 for `BRUCE_ADMIN` after **Refresh**.

## Measures (DAX)

| Measure | Formula |
|---|---|
| Observations | `COUNTROWS(VW_BI_PRICES)` |
| Markets | `DISTINCTCOUNT(VW_BI_PRICES[MARKET_NAME])` |
| Avg Price RWF | `ROUND(AVERAGE(VW_BI_PRICES[PRICE_RWF]), 0)` |
| Alerts | `COUNTROWS(VW_BI_ALERTS)` |
| Denied Attempts | `CALCULATE(COUNTROWS(VW_BI_AUDIT), VW_BI_AUDIT[RESULT] = "DENIED")` |
| Allowed Changes | `CALCULATE(COUNTROWS(VW_BI_AUDIT), VW_BI_AUDIT[RESULT] = "ALLOWED")` |

## Screenshots

| File | Shows |
|---|---|
| [`01_food_prices_page.jpg`](screenshots/01_food_prices_page.jpg) | Food prices page, filtered to Beans (dry) |
| [`02_alerts_security_before.jpg`](screenshots/02_alerts_security_before.jpg) | Alerts and security page before the demo: 13 denied attempts |
| [`03_alerts_security_after_refresh.jpg`](screenshots/03_alerts_security_after_refresh.jpg) | After the denied attempt and Refresh: 14 denied, `PW_CLERK` 3 |
| [`04_connected_to_pdb.jpg`](screenshots/04_connected_to_pdb.jpg) | Data source settings: `localhost:1521/c_28468_bruce_pricewatch_db` |

## Files

| Path | Purpose |
|---|---|
| [`sql/01_bi_reader_and_views.sql`](sql/01_bi_reader_and_views.sql) | Views, role `PW_BI_ROLE`, user `BI_READER`, and proof that it is read-only |
| [`sql/02_live_demo_denied_attempt.sql`](sql/02_live_demo_denied_attempt.sql) | The denied attempt used in the live demo |
| [`powerbi/FoodPriceWatch_Dashboard.pbix`](powerbi/FoodPriceWatch_Dashboard.pbix) | The Power BI report (2 pages, 6 measures) |
