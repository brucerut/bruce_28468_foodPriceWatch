# Test Results: Standalone Functions (`01_test_functions.sql`)

- **Student:** Bruce RUTAGENGWA (ID: 28468)
- **Group:** Wednesday Grp C
- **Project:** Rwanda Food Price Watch
- **PDB / Schema:** `c_28468_bruce_pricewatch_db` / `bruce_admin`

## Summary of Test Cases

| # | Subprogram Tested | Scenario Type | Input Summary | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|---|
| 1 | `fn_get_threshold_pct` | Normal | Valid `commodity_id` | Returns commodity threshold or default `25` | Returned threshold (`25` or custom value) | PASS |
| 2 | `fn_price_usd` | Normal | Valid positive `price_rwf` & `obs_month` | Returns rounded USD equivalent | Returned positive USD value | PASS |
| 3 | `fn_price_usd` | Edge | `0` RWF & valid `obs_month` | Returns `0` without divide/null failure | Returned `0` | PASS |
| 4 | `fn_pct_change` | Normal / Edge | Valid market, commodity, type, month | Returns `%` change or `NULL` if no prior month | Returned `%` or `NULL` | PASS |
| 5 | `fn_validate_observation` | Normal | Valid reference IDs, future month, positive price | Returns `'VALID'` | Returned `'VALID'` | PASS |
| 6 | `fn_validate_observation` | Invalid | Negative price (`-500`) | Raises custom error `-20012` | Caught `-20012` | PASS |
| 7 | `fn_get_threshold_pct` | Invalid | Non-existent `commodity_id` (`-999999`) | Raises custom error `-20002` | Caught `-20002` | PASS |
