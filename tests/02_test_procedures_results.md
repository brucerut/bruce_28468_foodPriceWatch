# Test results – procedures

- **Student:** Bruce RUTAGENGWA (ID 28468) · **Group:** Wednesday Grp C · **Project:** Rwanda Food Price Watch
- **Run in:** `C_28468_BRUCE_PRICEWATCH_DB BRUCE_ADMIN 2026-12-08 17:28:49` (PDB, user, date/time copied from the output)
- **Script:** [`tests/02_test_procedures.sql`](02_test_procedures.sql) · **Full output:** [`screenshots/p5_03_test_procedures_output.txt`](../screenshots/p5_03_test_procedures_output.txt)
- Error tests show the Oracle error code the subprogram raised (e.g. `-20012` = ORA-20012 with a plain-language message).

| ID | Type | Test case | Expected | Actual | Result |
|---|---|---|---|---|---|
| P01 | NORMAL | sp_record_price new month (Sep 2026, 650) -> mode | `INSERTED` | `INSERTED` | PASS |
| P02 | NORMAL | ... IN OUT counter 0 -> 1 | `1` | `1` | PASS |
| P03 | NORMAL | ... OUT observation_id continues after 157793 | `TRUE` | `TRUE` | PASS |
| P04 | EDGE | sp_record_price same month, date 17 Sep -> mode | `UPDATED` | `UPDATED` | PASS |
| P05 | EDGE | ... normalised to 1 Sep: same observation_id | `157814` | `157814` | PASS |
| P06 | INVALID | sp_record_price price 0 | `-20012` | `-20012` | PASS |
| P07 | INVALID | ... counter unchanged after the failure | `2` | `2` | PASS |
| P08 | INVALID | sp_record_price unknown market 999999 | `-20013` | `-20013` | PASS |
| P09 | INVALID | sp_record_price NULL IN OUT counter | `-20021` | `-20021` | PASS |
| P10 | NORMAL | sp_correct_observation 640 -> 600: IN OUT previous price | `640` | `640` | PASS |
| P11 | NORMAL | ... new price stored | `600` | `600` | PASS |
| P12 | INVALID | sp_correct_observation unknown observation -1 | `-20032` | `-20032` | PASS |
| P13 | INVALID | sp_correct_observation negative price -5 | `-20031` | `-20031` | PASS |
| P14 | NORMAL | sp_generate_alerts_bulk Jul 2026 = SQL count of spikes | `29` | `29` | PASS |
| P15 | EDGE | ... run again for Jul 2026: no duplicate alerts | `0` | `0` | PASS |
| P16 | EDGE | Sep 2026 Maize +20 % = exactly the threshold -> no alert (LIMIT 1) | `0` | `0` | PASS |
| P17 | NORMAL | Sep 2026 Maize +30 % > 20 % -> 1 alert | `1` | `1` | PASS |
| P18 | INVALID | sp_generate_alerts_bulk NULL month | `-20050` | `-20050` | PASS |
| P19 | NORMAL | sp_resolve_alert OPEN -> CONFIRMED | `CONFIRMED` | `CONFIRMED` | PASS |
| P20 | NORMAL | sp_resolve_alert CONFIRMED -> CLOSED (closed_at set) | `CLOSED` | `CLOSED` | PASS |
| P21 | NORMAL | ... OUT summary message | `Alert 50 moved from CONFIRMED to CLOSED.` | `Alert 50 moved from CONFIRMED to CLOSED.` | PASS |
| P22 | EDGE | sp_resolve_alert CLOSED -> CONFIRMED (not allowed) | `-20043` | `-20043` | PASS |
| P23 | INVALID | sp_resolve_alert unknown status REVIEWED | `-20041` | `-20041` | PASS |
| P24 | INVALID | sp_resolve_alert CLOSED without action_taken | `-20040` | `-20040` | PASS |
| P25 | INVALID | sp_resolve_alert unknown alert -1 | `-20042` | `-20042` | PASS |
| P26 | NORMAL | after ROLLBACK: price_observation count unchanged | `157793` | `157793` | PASS |
| P27 | NORMAL | after ROLLBACK: price_alert count unchanged | `0` | `0` | PASS |

**TOTAL: 27 tests, 27 PASS, 0 FAIL**

P14 compares the bulk procedure with an independent SQL count of July 2026 spikes (29). P26–P27 prove the test transaction was rolled back: the table counts are the same as before the test.
