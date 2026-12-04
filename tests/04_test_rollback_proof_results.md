# Test Results: Rollback Proof (`04_test_rollback_proof.sql`)

- **Student:** Bruce RUTAGENGWA (ID: 28468)
- **Group:** Wednesday Grp C
- **Project:** Rwanda Food Price Watch
- **PDB / Schema:** `c_28468_bruce_pricewatch_db` / `bruce_admin`

## Rollback Verification
1. Captured baseline counts from `price_observation` and `price_alert` before running the test transaction.
2. Inserted a valid test observation via `sp_record_price`, then intentionally passed a negative price (`-10`) on a second call to trigger an error.
3. Caught the exception, executed `ROLLBACK`, and requerying `price_observation` and `price_alert` confirmed `obs_before = obs_after` and `alert_before = alert_after` (zero lingering test rows).
