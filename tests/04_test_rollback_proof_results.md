# Test results – rollback proof

- **Student:** Bruce RUTAGENGWA (ID 28468) · **Group:** Wednesday Grp C · **Project:** Rwanda Food Price Watch
- **Run in:** `C_28468_BRUCE_PRICEWATCH_DB BRUCE_ADMIN 2026-12-08 17:29:34`
- **Script:** [`tests/04_test_rollback_proof.sql`](04_test_rollback_proof.sql) · **Full output:** [`screenshots/p5_05_test_rollback_output.txt`](../screenshots/p5_05_test_rollback_output.txt)

**Question:** how can we prove that a transaction which fails part-way leaves the data unchanged?

```
Step 1  recorded observation 157815 (INSERTED), 1 alert(s) created; observations now 157794
Step 2  failed as expected: ORA-20012: Price (RWF) must be strictly greater than 0.
Step 3  caller executed ROLLBACK for the whole unit of work
```

| Check | Before | After | Result |
|---|---|---|---|
| price_observation rows | 157793 | 157793 | PASS |
| price_alert rows | 0 | 0 | PASS |
| total of all prices (RWF) | 260483512 | 260483512 | PASS |

The procedure's own `SAVEPOINT` undid only the failed call (the first observation was still there after step 2), and the caller's `ROLLBACK` then removed the whole unit of work. That is why the procedures never `COMMIT`: the calling program decides.
