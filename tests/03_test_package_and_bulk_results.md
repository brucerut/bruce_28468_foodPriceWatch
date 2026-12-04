# Test Results: Package & Bulk Processing (`03_test_package_and_bulk.sql`)

- **Student:** Bruce RUTAGENGWA (ID: 28468)
- **Group:** Wednesday Grp C
- **Project:** Rwanda Food Price Watch
- **PDB / Schema:** `c_28468_bruce_pricewatch_db` / `bruce_admin`

## Summary of Test Cases

| # | Target Tested | Scenario Type | Details | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|---|
| 1 | `pkg_price_watch.get_threshold_pct` | Normal | Calls public package wrapper function | Returns commodity threshold without error | Returned threshold cleanly | PASS |
| 2 | `pkg_price_watch.generate_alerts_bulk` | Edge / Bulk | Runs bulk alert scan with small `LIMIT => 2` | Processes batches iteratively via `BULK COLLECT` and `FORALL` | Completed multi-batch scan cleanly | PASS |
| 3 | `priv_compute_pct_delta` | Encapsulation | Defined only inside `pkg_price_watch` body | Hidden from external caller scope (`PLS-00302` if called directly outside body) | Encapsulated in package body | PASS |
