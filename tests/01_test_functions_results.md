# Test results – functions

- **Student:** Bruce RUTAGENGWA (ID 28468) · **Group:** Wednesday Grp C · **Project:** Rwanda Food Price Watch
- **Run in:** `C_28468_BRUCE_PRICEWATCH_DB BRUCE_ADMIN 2026-12-08 17:28:05` (PDB, user, date/time copied from the output)
- **Script:** [`tests/01_test_functions.sql`](01_test_functions.sql) · **Full output:** [`screenshots/p5_02_test_functions_output.txt`](../screenshots/p5_02_test_functions_output.txt)
- Error tests show the Oracle error code the subprogram raised (e.g. `-20012` = ORA-20012 with a plain-language message).

| ID | Type | Test case | Expected | Actual | Result |
|---|---|---|---|---|---|
| F01 | NORMAL | fn_get_threshold_pct(51 Maize, staple) | `20` | `20` | PASS |
| F02 | NORMAL | fn_get_threshold_pct(68 Cassava, non-staple) | `25` | `25` | PASS |
| F03 | EDGE | fn_get_threshold_pct(new commodity, no threshold row) | `25` | `25` | PASS |
| F04 | INVALID | fn_get_threshold_pct(NULL) | `-20001` | `-20001` | PASS |
| F05 | INVALID | fn_get_threshold_pct(-999999 unknown commodity) | `-20002` | `-20002` | PASS |
| F06 | NORMAL | fn_price_usd(433.33 RWF, Jan 2025; rate 1,373.63) | `.3155` | `.3155` | PASS |
| F07 | EDGE | fn_price_usd(0 RWF, Jan 2025) | `0` | `0` | PASS |
| F08 | EDGE | fn_price_usd(1470.59, Dec 2026: no rate yet -> Aug 2026 rate) | `1` | `1` | PASS |
| F09 | INVALID | fn_price_usd(-10 RWF) | `-20005` | `-20005` | PASS |
| F10 | INVALID | fn_price_usd(100, Jan 1999 = before any rate) | `-20006` | `-20006` | PASS |
| F11 | INVALID | fn_price_usd(NULL price) | `-20004` | `-20004` | PASS |
| F12 | NORMAL | fn_pct_change(Mugera Maize Retail Nov 2024: 437.25->586.46) | `34.12` | `34.12` | PASS |
| F13 | NORMAL | fn_pct_change(... Dec 2024: 586.46->571.25, a fall) | `-2.59` | `-2.59` | PASS |
| F14 | EDGE | fn_pct_change(... Oct 2016 = first price, no history) | `NULL` | `NULL` | PASS |
| F15 | INVALID | fn_pct_change(month with no price) | `-20009` | `-20009` | PASS |
| F16 | INVALID | fn_pct_change(NULL market) | `-20008` | `-20008` | PASS |
| F17 | NORMAL | fn_validate_observation(Mugera, Maize, Retail, Sep 2026, 450) | `VALID` | `VALID` | PASS |
| F18 | EDGE | fn_validate_observation(price 0.01 = smallest valid) | `VALID` | `VALID` | PASS |
| F19 | EDGE | fn_validate_observation(price 0 = boundary, rejected) | `-20012` | `-20012` | PASS |
| F20 | INVALID | fn_validate_observation(price -500) | `-20012` | `-20012` | PASS |
| F21 | INVALID | fn_validate_observation(unknown market 999999) | `-20013` | `-20013` | PASS |
| F22 | INVALID | fn_validate_observation(NULL month) | `-20011` | `-20011` | PASS |

**TOTAL: 22 tests, 22 PASS, 0 FAIL**

Example of the message a user sees: `ORA-20012: Price (RWF) must be strictly greater than 0.`
