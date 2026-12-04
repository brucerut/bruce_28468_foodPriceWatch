# Test Results: Standalone Procedures (`02_test_procedures.sql`)

- **Student:** Bruce RUTAGENGWA (ID: 28468)
- **Group:** Wednesday Grp C
- **Project:** Rwanda Food Price Watch
- **PDB / Schema:** `c_28468_bruce_pricewatch_db` / `bruce_admin`

## Summary of Test Cases

| # | Subprogram Tested | Scenario Type | Parameter Modes Exercised | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|---|
| 1 | `sp_record_price` | Normal (Insert) | `IN`, `OUT`, `IN OUT` | Inserts observation, sets `o_operation_mode = 'INSERTED'`, increments counter | Inserted row and updated counter | PASS |
| 2 | `sp_record_price` | Edge (Update) | `IN`, `OUT`, `IN OUT` | Updates existing grain row, sets `o_operation_mode = 'UPDATED'`, increments counter | Updated row and incremented counter | PASS |
| 3 | `sp_correct_observation` | Normal | `IN`, `IN OUT` | Updates `price_rwf` and returns previous price in `io_previous_rwf` | Returned previous price and updated row | PASS |
| 4 | `sp_generate_alerts_bulk` | Normal | `IN`, `OUT`, `IN OUT` | Scans target month via explicit cursor + `BULK COLLECT` + `FORALL` and creates alerts | Generated spike alerts cleanly | PASS |
| 5 | `sp_resolve_alert` | Normal | `IN`, `OUT` | Updates alert status/action/reviewer and returns summary message | Updated alert and returned summary | PASS |
| 6 | `sp_record_price` | Invalid | `IN`, `OUT`, `IN OUT` | Rejects `0` price with error and rolls back test transaction | Caught error and rolled back cleanly | PASS |
