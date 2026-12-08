# Test results – package and bulk processing

- **Student:** Bruce RUTAGENGWA (ID 28468) · **Group:** Wednesday Grp C · **Project:** Rwanda Food Price Watch
- **Run in:** `C_28468_BRUCE_PRICEWATCH_DB BRUCE_ADMIN 2026-12-08 17:29:32` (PDB, user, date/time copied from the output)
- **Script:** [`tests/03_test_package_and_bulk.sql`](03_test_package_and_bulk.sql) · **Full output:** [`screenshots/p5_04_test_package_output.txt`](../screenshots/p5_04_test_package_output.txt)
- Error tests show the Oracle error code the subprogram raised (e.g. `-20012` = ORA-20012 with a plain-language message).

| ID | Type | Test case | Expected | Actual | Result |
|---|---|---|---|---|---|
| K01 | NORMAL | pkg.get_threshold_pct(51) = fn_get_threshold_pct(51) | `20` | `20` | PASS |
| K02 | NORMAL | pkg.convert_to_usd(433.33, Jan 2025) | `.3155` | `.3155` | PASS |
| K03 | NORMAL | pkg.calc_mom_pct_change (uses private helper) Nov 2024 | `34.12` | `34.12` | PASS |
| K04 | EDGE | pkg.calc_mom_pct_change first price -> NULL | `NULL` | `NULL` | PASS |
| K05 | NORMAL | pkg constant c_default_threshold_pct | `25` | `25` | PASS |
| K06 | INVALID | pkg.calc_mom_pct_change NULL market | `-20060` | `-20060` | PASS |
| K07 | INVALID | call private priv_compute_pct_delta from outside | `PLS-00302` | `PLS-00302` | PASS |
| K08 | NORMAL | generate_alerts_bulk LIMIT 500 (1 batch) = alerts | `29` | `29` | PASS |
| K09 | EDGE | generate_alerts_bulk LIMIT 2 (15 batches) = same alerts | `29` | `29` | PASS |

**TOTAL: 9 tests, 9 PASS, 0 FAIL**

K07: `priv_compute_pct_delta` exists only in the package body, so a call from outside fails at compile time with PLS-00302. K08–K09: fetching in batches of 2 (BULK COLLECT … LIMIT 2, 15 batches) gives the same 29 alerts as one batch of 500.
