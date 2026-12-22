# Lab 03 Gate 01 — Submission (Module 3, local PostgreSQL)

Date: 2026-12-20, run locally with Docker Compose on Apple Silicon (no AWS resources created).

## Acceptance checklist → evidence

| Acceptance item | Result | Evidence |
|---|---|---|
| `docker compose ps` shows healthy DB and running API | db `Up (healthy)`, api `Up` on 127.0.0.1:8080; Postgres 5432 not published to host | [`lab3-gate01-02-compose-up-healthy.png`](lab3-gate01-02-compose-up-healthy.png) |
| Prior Lab 02 `/ready`, `/v1/interest` still work through real COBOL | `/ready` 200; [`verify.sh`](../code/scripts/verify.sh) PASS includes COBOL interest | `lab3-gate01-03-…png`, `lab3-gate01-05-…png` |
| Accounts 1001 and 1002 return synthetic balances | 1000.00 / 500.00 | [`lab3-gate01-03-api-health-and-balances.png`](lab3-gate01-03-api-health-and-balances.png) |
| A successful $25 transfer changes balances exactly once | POSTED, then 975.00 / 525.00 | [`lab3-gate01-04-transfer-and-replay.png`](lab3-gate01-04-transfer-and-replay.png) |
| Replaying a UUID does not change balances | replay returned `"replayed":true`, balances unchanged | [`lab3-gate01-04-transfer-and-replay.png`](lab3-gate01-04-transfer-and-replay.png) |
| Reusing UUID with changed payload returns 409 | 409 `idempotency key reused for different transfer` | [`lab3-gate01-07-negative-tests-409-422-404.png`](lab3-gate01-07-negative-tests-409-422-404.png) |
| Insufficient funds returns 409 with no partial posting | 409 `insufficient funds`, balances unchanged 973.75 / 526.25 | `lab3-gate01-07-…png` |
| Each posted transfer has 2 ledger entries summing to 0 | both transfers: rows=2, net=0 | [`lab3-gate01-05-verify-pass-and-ledger-sql.png`](lab3-gate01-05-verify-pass-and-ledger-sql.png) |
| API restart preserves balances | after `restart api`, 1001 still 973.75 | [`lab3-gate01-06-api-restart-persistence.png`](lab3-gate01-06-api-restart-persistence.png) |
| Database unavailable changes `/db/ready` to 503 | db stopped: /health 200, /ready 200, /db/ready 503; restarted: all 200 | [`lab3-gate01-08-db-stop-503-and-recovery.png`](lab3-gate01-08-db-stop-503-and-recovery.png) |
| Volume deleted when lab is complete | `seir-m3-lab03_pgdata` Removed | [`lab3-gate01-09-cleanup-volume-removed.png`](lab3-gate01-09-cleanup-volume-removed.png) |

Also: invalid amounts `1.001`, `-5.00`, `1e2`, `0.00` → 422 each; account 9999 → 404 ([`lab3-gate01-07`](lab3-gate01-07-negative-tests-409-422-404.png)).

## Sample synthetic transaction UUID

`f19fa4e6-7a7f-408d-a82f-8f3ec916e926`: $25.00 from 1001 to 1002, POSTED. Replay returned `replayed:true`.

## Ledger SQL output

```text
 account_id | balance_cents
------------+---------------
       1001 |         97375
       1002 |         52625

             transfer_id              | rows | net
--------------------------------------+------+-----
 f19fa4e6-7a7f-408d-a82f-8f3ec916e926 |    2 |   0
 f6336116-976c-4e17-8376-b51a4eab7914 |    2 |   0
```

## Discussion: atomicity, idempotency and locking

_(Draft. Reword in your own voice before submitting.)_

Atomicity means a transfer either happens completely or not at all. The debit from 1001, the credit to 1002, the `transfers` row and the two `ledger_entries` are written inside one PostgreSQL transaction, and any error rolls all of them back. I saw this when the $5,000 transfer was rejected with 409 "insufficient funds": no transfer row was kept and both balances stayed at 973.75 and 526.25, so there was no half-finished posting. The ledger query shows the same thing from the database side, because every transfer has exactly two entries that net to zero, so money only moved and was never created or lost. Idempotency comes from the client-supplied `transfer_id` UUID, which is a unique key. When I sent the identical $25 request twice, the second call returned `"replayed":true` and the balances did not change. That matters because a client that retries after a timeout must not pay twice. Reusing the same UUID with a different amount returned 409, so the key can't be used to slip in a second, different transfer. Locking protects against two transfers running at the same time: the code locks both account rows with `SELECT … FOR NO KEY UPDATE`, always in ascending account-ID order, so concurrent transfers queue up instead of both reading the same old balance and double-spending. The consistent lock order also prevents deadlocks, and `FOR NO KEY UPDATE` is used instead of `FOR UPDATE` because the earlier `transfers` insert already holds key-share locks on those rows. Storing balances as integer cents avoids floating-point rounding errors. This gate only exercised single requests, so the concurrency behavior is by design here and is load-tested in Gate 03.
