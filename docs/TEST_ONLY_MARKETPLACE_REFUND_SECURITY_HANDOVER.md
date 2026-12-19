# TEST-Only Marketplace Refund Security Review — Handover

**Last updated:** 2026-11-30 (environment interpretation corrected using the user's verified 26-Nov environment reference)  
**Status:** STAGE 5 CONTROLLED CONCURRENCY TEST PASSED — final evidence recorded in Section 10  
**Repository:** `oyeleketemitope787-sys/temmy-smart-classroom-test`  
**Branch:** `main`  
**Database project:** `temmy-smart-classroom-test`, ref `askhdgmjqezvwavfhqzj`, region `ap-northeast-1`; separate from original `temmy-smart-classroom` project  
**Application:** [TEST site](https://oyeleketemitope787-sys.github.io/temmy-smart-classroom-test/)  
**Production boundary:** Do not modify the production repository, production site, or production database.

---

> ## ENVIRONMENT INTERPRETATION — VERIFIED CORRECTION
> The user supplied the environment reference `Temmy_Smart_Classroom_Ubuntu_Supabase_TEST_REFERENCE_2026-11-26`, whose Section 11 records the 26-Nov dashboard comparison. It confirms two distinct Supabase projects: original `temmy-smart-classroom` in `ap-southeast-1` (paused at that time), and TEST `temmy-smart-classroom-test` in `ap-northeast-1`, project ref `askhdgmjqezvwavfhqzj`. Both projects show a `PRODUCTION` badge beside their own `main` branch. The badge identifies the primary branch within that individual project; it does not make the TEST project the original Temmy production project.
>
> Therefore the 30-Nov screenshot's `PRODUCTION` badge is **not by itself a reason to block TEST work**. The earlier handover warning that treated this badge as evidence that the target was the original production database was incorrect and is superseded by the user's verified environment reference.
>
> Continue to use only the separate TEST project `temmy-smart-classroom-test` (`askhdgmjqezvwavfhqzj`) and TEST repository. Before database operations, verify the dashboard project name and project ref match those values. Never switch to the original project or its repository. The TEST project's `main` branch is its primary branch; it is not a separate preview database branch. This project separation is established, but does not imply preview-branch isolation.
>
> The screenshot's `ROLLBACK;` returned `Success. No rows returned`. This confirms the statement ran in that SQL Editor session; it does not establish the cleanup status of the separate WSL psql sessions. The second screenshot is another browser/incognito SQL Editor view, not proof of two WSL database connections.

## 1. Purpose and current objective

This document is the continuity record for Stage 5 of the TEST marketplace refund security review. It records completed checks, exact test identifiers, environment setup, known limitations, and the next safe action so work can resume without repeating completed steps.

The objective was to prove that two independently connected PostgreSQL sessions cannot both successfully persist refunds for the same marketplace purchase when they use different request IDs. The separate TEST project was positively identified, and the controlled test was completed; see Section 10.

**The controlled two-connection test and committed database state were verified on 30-Nov-2026; see Section 10 for observed evidence and limitations.**

## 2. Environment and safety boundary

| Item | Verified value |
|---|---|
| TEST repository | `oyeleketemitope787-sys/temmy-smart-classroom-test` |
| Local TEST path | `~/projects/temmy-smart-classroom-test` |
| TEST branch recorded for current repository work | `main` |
| Dashboard-observed project ref | `askhdgmjqezvwavfhqzj` — belongs to the separate `temmy-smart-classroom-test` project; its `PRODUCTION` badge identifies that project's own primary `main` branch |
| TEST Supabase host | `aws-0-ap-northeast-1.pooler.supabase.com` |
| Connection method | Session Pooler |
| Database | `postgres` |
| Database role used by psql | `postgres` |
| Client / server versions | psql 18.6 / PostgreSQL 17.11 |
| SSL | TLS 1.3 |
| Production repository | `oyeleketemitope787-sys/temmy-smart-classroom` |
| Production site | `https://classroom.stgloriousschool.org` |

The database password was reset during connection troubleshooting for the TEST project ref above; the project is `temmy-smart-classroom-test` in `ap-northeast-1`, separate from the paused original project. The user retained the generated password and successfully connected afterward. **Never record the password, full connection URI with credentials, or any other secret in this document, GitHub, screenshots, or chat.**

The successful connection identity query returned database `postgres`, user `postgres`, server version `17.11`, and an IPv6 server address. The Session Pooler host and project-specific username were used. The SQL identity query alone does not prove environment identity. However, the user's 26-Nov dashboard comparison independently confirms that this project ref belongs to the separate TEST project, not the original Temmy project. The `PRODUCTION` badge is the primary branch label within the TEST project.

## 3. Deployed refund function and database protections

The deployed function inspected in TEST is:

`public.refund_marketplace_purchase(p_request_id uuid, p_purchase_id uuid) RETURNS jsonb`

Properties observed:
- PL/pgSQL, `SECURITY DEFINER`
- `SET search_path TO ''`
- obtains teacher identity using `auth.uid()`
- rejects null teacher identity and null inputs
- registers a refund request using `INSERT ... ON CONFLICT DO NOTHING`
- looks up and locks the request row using `FOR UPDATE`
- returns the stored JSON result for a completed retry using the same request ID
- locks the purchase, original point transaction, and student account using `FOR UPDATE`
- validates purchase ownership and original debit consistency
- rejects an already refunded purchase or already reversed original transaction
- inserts one reversal ledger transaction with action type `undo`
- restores `spendable_points` only; aggregate points are intentionally unchanged
- updates purchase refund fields and stores the idempotent result

### Constraints confirmed in TEST

| Constraint | Definition |
|---|---|
| `marketplace_refund_requests_pk` | PRIMARY KEY (`teacher_id, request_id`) |
| `marketplace_refund_requests_purchase_unique` | UNIQUE (`purchase_id`) |
| `marketplace_refund_requests_purchase_id_fkey` | FOREIGN KEY (`purchase_id`) REFERENCES `purchases(id)` |
| `marketplace_refund_requests_teacher_id_fkey` | FOREIGN KEY (`teacher_id`) REFERENCES `teacher_profiles(id)` |

The unique constraint on `purchase_id` is the key database-level guard against two different request IDs registering refunds for the same purchase. The expected conflict path is that the second insert waits for the first transaction's outcome; if the first commits, the second insert does nothing and the second request-ID lookup finds no matching row, causing the function to raise an exception. This is a reasoned expectation from the function and constraint, **not yet a completed concurrent test result**.

## 4. Earlier security and behavior checks already completed

### 4.1 Function access and request-table privileges

Previously inspected TEST results:
- RLS enabled on `marketplace_refund_requests`; no policies were present.
- Direct table privileges for `anon` and `authenticated` were false.
- Function is `SECURITY DEFINER`, with empty search path.
- Function ACL showed `authenticated` and `postgres` can execute; `anon` and `PUBLIC` cannot.
- Authenticated execute was not grantable onward.

### 4.2 Duplicate-refund and idempotency checks

A browser refund test on purchase `87c9d362-dd00-433d-9637-bdd009916153` completed successfully:
- original debit: `b6bea297-cd9c-4035-b942-3379f33a6587`
- refund transaction: `2225f316-1eda-406d-a203-ecc15465aba9`
- request ID: `3d703715-dd65-4c71-9538-bea2166a7891`
- student spendable balance restored to 2
- aggregate points remained 212
- ledger count remained 90 after the duplicate/retry checks
- same-request retry returned the stored result and same refund transaction ID
- a different request ID did not create a second persistent refund in the rollback-protected test

A separate two-browser test used purchase `7e93a42c-0f10-4b29-9603-4f4637108eee`. The first browser succeeded and the second was rejected with:
`This purchase already has a refund request or cannot be processed.`
Verified persistent state:
- one refund transaction: `a279cee0-ec60-4d8e-8c6d-648437a61f03`
- spendable balance 2
- aggregate points 212
- ledger count 92
- valid refund transaction count 1

This was a near-simultaneous two-browser/API-level test, not proof of overlapping database transactions.

### 4.3 Ownership test

Teacher A: `cdcce98c-e392-4407-8bdd-92cb54de6946`  
Teacher B: `2213c4d8-8011-49fe-8dd5-c414d59814c7`

A rollback-protected cross-teacher attempt did not persist a refund request, reversal, purchase refund, or balance change. The function definition explicitly checks that the authenticated teacher owns the purchase. The exact rejection message was not captured in that test.

### 4.4 Historical purchase data repair

Six historical TEST purchases had a null `point_transaction_id`, but each had one exact matching, unreversed marketplace debit. A guarded repair linked the six purchases to their corresponding original debit transaction IDs. Each candidate was validated by student, teacher, points, action type, source, and timestamp before update.

Post-repair verification:
- all six purchase-to-debit links passed
- no refund fields were changed
- student spendable balance: 2
- aggregate points: 212
- ledger transaction count: 90
- net ledger points: 2
- repaired purchase debit count: 6
- repaired debit points: -210

No new ledger transactions or point balance changes were created by the repair.

### 4.5 Purchases RLS observation

TEST policies observed:
- INSERT policy `Teachers can create purchases`, checking teacher ownership and that the student belongs to a class owned by the teacher.
- SELECT policy `Teachers can view purchases`, scoped by `teacher_id = auth.uid()`.
- No UPDATE policy was returned for purchases.
- Authenticated table grants included UPDATE at the SQL privilege layer, but the absence of an UPDATE RLS policy prevents ordinary authenticated updates through RLS. Do not misread `is_grantable = NO` as meaning the privilege itself is denied.

## 5. Disposable purchase reserved for the controlled concurrency test

This purchase was created specifically for the concurrency experiment and remains unrefunded as of the latest verification:

| Field | Value |
|---|---|
| Purchase ID | `d21231f3-76f3-4db4-937b-33f6d1db51f3` |
| Student ID | `0cf1c3fc-dbe9-48f6-ac1a-5c5b6888b9b4` |
| Teacher ID | `cdcce98c-e392-4407-8bdd-92cb54de6946` |
| Points spent | 1 |
| Original debit transaction | `51c04ecc-2607-47de-9832-0fa24e5a85c1` |
| Original purchase creation time | `2026-11-30 03:59:44.524556+00` |
| Baseline spendable points | 1 |
| Baseline aggregate points | 212 |
| Baseline ledger count | 93 |
| Refund timestamp | NULL |
| Refund transaction ID | NULL |

Last pre-test verification returned the purchase, correct student/teacher IDs, one point spent, original debit linked, both refund fields NULL, spendable balance 1, and aggregate points 212.

### Earlier invalid SQL Editor concurrency attempt

Two calls returned success JSON with different refund transaction IDs:
- request A: `a1111111-1111-4111-8111-111111111111`, returned transaction `17dae3de-caa2-4309-abb8-f5bd958ed226`
- request B: `b2222222-2222-4222-8222-222222222222`, returned transaction `54ffb263-ba53-4423-9800-8e689d401aed`

Subsequent database reads showed neither request row nor either refund ledger transaction persisted. Purchase remained unrefunded and account remained at spendable 1, aggregate 212, ledger count 93. The likely explanation is that the SQL Editor transaction batches were not committed/persisted as expected. The successful function responses were provisional and **must not be treated as proof of two persisted refunds or as a valid concurrency result**.

## 6. Direct psql setup and stopping point — DO NOT RECONNECT TO THIS TARGET

The user successfully installed/used:
`psql (PostgreSQL) 18.6`

The TEST Session Pooler connection command used (contains no password):
```bash
psql "host=aws-0-ap-northeast-1.pooler.supabase.com port=5432 dbname=postgres user=postgres.askhdgmjqezvwavfhqzj sslmode=require" -W
```

Two PostgreSQL client sessions were previously established using `psql` against the pooler host associated with this TEST project ref. The branch-level `PRODUCTION` badge is not the separate paused Production project. Reconnect only after visually confirming `temmy-smart-classroom-test` and ref `askhdgmjqezvwavfhqzj` in the Dashboard; never use the separate `temmy-smart-classroom` project:
- Parent/Session A backend PID observed: `2623306`
- Nested child/Session B backend PID observed: `2624059`
- Both report database `postgres`, role `postgres`.
- Both sessions were configured with the TEST teacher subject:
  `cdcce98c-e392-4407-8bdd-92cb54de6946`
- In both sessions, `auth.uid()` and `current_setting('request.jwt.claim.sub', true)` returned that teacher UUID after setting the claim transaction-locally.

The user opened Session B from Session A using psql's shell escape:
```psql
\! psql "host=aws-0-ap-northeast-1.pooler.supabase.com port=5432 dbname=postgres user=postgres.askhdgmjqezvwavfhqzj sslmode=require" -W
```

This is a separate child psql process and a separate backend connection. Session B's current backend PID was verified as `2624059`. Session A's PID had previously been verified as `2623306`.

### IMPORTANT CURRENT TERMINAL STATE — pending cleanup

Both sessions have open transactions from preparation:
- Session A ran `BEGIN;` and transaction-local `set_config('request.jwt.claim.sub', ..., true)`.
- Session B ran `BEGIN;` and transaction-local `set_config('request.jwt.claim.sub', ..., true)`.
- No refund function was called in these current psql sessions.
- No commit was issued.
- Latest user-visible instruction was to roll back Session B, quit the child psql, then roll back Session A.

**Resume with cleanup only:**

1. In the currently active child Session B prompt, run:
   ```sql
   ROLLBACK;
   ```
2. Then run:
   ```psql
   \q
   ```
   This exits child Session B and returns to parent Session A.
3. In parent Session A, run:
   ```sql
   ROLLBACK;
   ```
4. Do not call the refund function during cleanup.

These rollbacks only close the empty preparation transactions and clear transaction-local JWT settings. They do not alter the purchase, points account, or ledger.

## 7. Next planned work — controlled TEST concurrency test pending

The TEST target is the separate Supabase project `temmy-smart-classroom-test`, ref `askhdgmjqezvwavfhqzj`, region `ap-northeast-1`. The `PRODUCTION` badge on its `main` branch is the primary-branch label within that separate TEST project, not the original Temmy project. Before the next database operation, visually confirm the project name and ref in the dashboard. Then finish cleaning up the existing WSL psql sessions and establish two independent WSL terminal connections to this exact TEST project. Do not use the original `temmy-smart-classroom` project or repository.

Before any refund call:
1. Confirm both connections point to TEST and have distinct backend PIDs.
2. Start a transaction in each session.
3. Set the transaction-local JWT subject in each session to the TEST teacher ID.
4. Verify `auth.uid()` in both sessions.
5. Recheck the disposable purchase and baseline account state.
6. Use distinct, fresh request IDs for the two attempts.
7. Session A calls the refund function and remains uncommitted while holding its transaction open.
8. Session B calls the refund function for the same purchase with a different request ID. It should block on the unique purchase constraint while A remains open.
9. Commit Session A.
10. Observe Session B: it should then fail with the expected duplicate-request exception. If it succeeds, do not commit it; capture the result and roll back immediately.
11. Verify persisted state from a third read-only connection after the transactions finish:
   - purchase has one refund timestamp and one refund transaction ID
   - exactly one refund request exists for the purchase
   - exactly one valid reversal transaction exists for the original debit
   - spendable balance increased by exactly 1 (from 1 to 2)
   - aggregate points remain 212
   - ledger count increases from 93 to 94
   - ledger net points remain 1 (the original -1 debit plus +1 refund)
12. Record actual timings, outputs, backend PIDs, request IDs, and final verification. Do not overstate the result.

**Important test design caution:** In a PL/pgSQL function, an exception aborts the current transaction unless handled by a surrounding savepoint/exception block. Session B's expected exception should be captured carefully. The test operator must explicitly roll back Session B after the exception. Do not issue a commit on Session B after an error.

## 8. Credentials and operational lessons

- Do not paste database passwords or credential-bearing connection URIs into chat, GitHub, screenshots, shell history, or this document.
- The user experienced WSL clipboard trouble. At a hidden password prompt, no characters or asterisks appear while typing/pasting; this is normal.
- The generated TEST password was retained by the user. Do not ask for it.
- The successful direct connection proved the pooler was reachable. Earlier authentication failures were resolved when the user used the saved generated password.
- The Supabase REST URL (`https://...supabase.co/rest/v1/`) is not a PostgreSQL URI and cannot be passed to `psql`.
- Use Session Pooler because the direct connection may require IPv6; do not switch to direct connection without a reason.
- Never repeat the SQL Editor concurrency attempt as if it were a valid test.
- The 26-Nov environment reference confirms project ref `askhdgmjqezvwavfhqzj` is the separate `temmy-smart-classroom-test` Supabase project. Its `PRODUCTION` badge labels that project's own primary `main` branch.
- Before database operations, verify both project name and ref in the dashboard. Never change the original `temmy-smart-classroom` project or repository.

## 9. Completion criteria for Stage 5

Stage 5 concurrency review can be marked complete only when:
- a genuine two-independent-connection test is completed,
- the second request is demonstrably blocked/rejected after the first commits,
- only one refund persists,
- all point and purchase invariants are verified,
- results are documented with clear distinction between observed facts and expected behavior.

Environment identity is confirmed as the separate TEST project. The earlier pending status in this section is superseded by the completed 30-Nov-2026 controlled test documented in Section 10.


## 10. Controlled two-session concurrency test — completed 30-Nov-2026

**Outcome: PASSED.** This is the authoritative completion record for the controlled two-session test. It supersedes the pending status and planned steps in Sections 5–7 and 9 where they conflict with the completed test below. All work was performed against the separate TEST project and TEST repository. Production was not used or modified.

### 10.1 Fresh disposable purchase and baseline

A fresh one-point purchase was created through the TEST website on 30-Nov-2026:

| Field | Observed value |
|---|---|
| Purchase ID | `ec4dd879-ba92-4d20-a060-d73ac5213eae` |
| Student ID | `0cf1c3fc-dbe9-48f6-ac1a-5c5b6888b9b4` |
| Teacher ID | `cdcce98c-e392-4407-8bdd-92cb54de6946` |
| Points spent | 1 |
| Original debit transaction | `d4681202-c580-4999-97fb-cdfbd5dd59d7` |
| Purchase time | `2026-11-30 08:37:39.583877+00` |
| Baseline spendable points after purchase | 1 |
| Baseline aggregate points | 212 |

### 10.2 Independent sessions and timeout handling

Two independent psql sessions were verified by distinct backend PIDs:

| Session | Backend PID | Teacher subject | Statement timeout during test |
|---|---:|---|---|
| A | `2633273` | `cdcce98c-e392-4407-8bdd-92cb54de6946` | 2min |
| B | `2635575` | `cdcce98c-e392-4407-8bdd-92cb54de6946` | 5min |

Session B's timeout was changed with session-scoped `SET statement_timeout = '5min'`; the database-wide setting was not changed. After the test, Session B ran `RESET statement_timeout` and verified that its value returned to `2min`. The database-wide setting remained `2min`; `lock_timeout` remained `0`.

### 10.3 Concurrent execution and observed outcomes

1. Session A began a transaction and called `refund_marketplace_purchase` for purchase `ec4dd879-ba92-4d20-a060-d73ac5213eae`, using request ID `a3333333-3333-4333-8333-333333333333`.
2. The function returned success with one point refunded and refund transaction ID `0c9fc397-fb72-4115-9c34-fb8497fa3917`. Session A's transaction was deliberately left open.
3. Session B called the same function for the same purchase using different request ID `b4444444-4444-4444-8444-444444444444`. The call remained pending while Session A was uncommitted.
4. Session A committed.
5. Session B completed without statement timeout and returned the expected error:
   `This purchase already has a refund request or cannot be processed.`
6. Session B did not create a second refund request or reversal. The duplicate request was also re-issued once after completion and returned the same expected rejection; no additional write was observed.

This is the successful controlled overlapping-transaction test. No exact lock-wait duration was recorded, so none is claimed.

### 10.4 Persisted database verification

**Refund request table:** Querying `marketplace_refund_requests` by the purchase ID returned exactly one row:

- teacher ID: `cdcce98c-e392-4407-8bdd-92cb54de6946`
- request ID: `a3333333-3333-4333-8333-333333333333`
- purchase ID: `ec4dd879-ba92-4d20-a060-d73ac5213eae`

The competing Session B request ID `b4444444-4444-4444-8444-444444444444` was not inserted.

**Purchase record:** `public.purchases` showed:

- original debit ID `d4681202-c580-4999-97fb-cdfbd5dd59d7`
- `points_spent = 1`
- populated `refunded_at = 2026-11-30 08:56:31.040901+00`
- `refund_transaction_id = 0c9fc397-fb72-4115-9c34-fb8497fa3917`

**Ledger:** Querying the original debit and rows whose `reverses_transaction_id` referenced it returned exactly two rows:

| Transaction ID | Points | Action type | Link |
|---|---:|---|---|
| `d4681202-c580-4999-97fb-cdfbd5dd59d7` | -1 | `marketplace_purchase` | Original debit |
| `0c9fc397-fb72-4115-9c34-fb8497fa3917` | +1 | `undo` | Reverses the original debit |

**Student account:** `public.student_point_accounts` returned:

- `spendable_points = 2` (baseline before refund was 1)
- `aggregate_points = 212` (unchanged)

These checks confirm one committed refund, one linked reversal, restoration of the one spendable point, and no aggregate-points increase.

### 10.5 Earlier timeout attempt and interpretation

An earlier controlled attempt on a different disposable purchase (`d21231f3-76f3-4db4-937b-33f6d1db51f3`) used the default two-minute statement timeout. Session B's overlapping request was cancelled by statement timeout while waiting on the unique-index conflict; after Session A committed, a retry was correctly rejected as already refunded. That first attempt was recorded as incomplete, not as a concurrency pass.

The successful repeat used a fresh purchase and a five-minute timeout set only in Session B. Session B then completed normally after Session A committed and returned the expected duplicate rejection. The timeout was reset to its original two-minute session value afterward. This evidence supports the duplicate-refund concurrency protection; it does not establish that five minutes is a universal operational requirement or that every possible contention scenario has been tested.

### 10.6 Stage 5 conclusion

**Stage 5 controlled concurrency test: PASSED.**

Evidence supports:
- two independently connected sessions with distinct backend PIDs
- Session B's competing request remained pending while Session A's refund transaction was uncommitted
- Session A committed one refund
- Session B then completed normally and was rejected as a duplicate
- exactly one refund request persisted for the purchase
- exactly one reversal ledger entry persisted and referenced the original debit
- purchase refund fields point to the committed refund transaction
- spendable balance was restored from 1 to 2
- aggregate points remained 212
- Session B's timeout was restored to 2min
- no database-wide timeout changes were made
- production repository, site, and database were not used or modified

The initial two-minute timeout attempt remains documented as an incomplete attempt; the successful five-minute session-scoped repeat is the passing controlled test. The review may proceed to the next planned security-review stage, while retaining the TEST-only boundary.
