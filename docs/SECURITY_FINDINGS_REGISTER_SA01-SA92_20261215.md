# Temmy Smart Classroom — Consolidated Security Findings Register

**Register date:** 2026-12-15  
**Repository:** `oyeleketemitope787-sys/temmy-smart-classroom-test`  
**Documentation branch:** `docs/live-activity-deployment-and-security-register-2026-12-15`  
**Scope:** Read-only review of the active TEST Supabase database, legacy Live Activity/assessment compatibility, and proposed Structured Assessment migration contracts.  
**Status:** Findings register only. This document does not authorize SQL changes, migrations, application edits, commits to deployment branches, or deployment.  
**Environment identity:** Active TEST Supabase project `temmy-smart-classroom-test`, project ref `askhdgmjqezvwavfhqzj`, Tokyo. The separate `temmy-smart-classroom` project is paused and represents Main/Production. Do not infer environment from a branch named `main`.

## Executive summary

- Findings SA-01 through SA-92 are consolidated below to prevent repeated inspection.
- SA-D01 is the approved compatibility decision: preserve legacy `live_assessment`; new Structured Assessments use `structured_assessment`; do not convert historical records.
- The proposed Structured Assessment schema is not installed in the inspected TEST baseline: none of the nine proposed tables or attempt columns were present.
- Five existing scored `student_activity_records` must be preserved. Two existing `live_assessment` activities remain legacy activities.
- The review has identified material migration, legacy RPC, direct-write privilege, access-code expiry/lockout, and audit-history gaps.
- The recent audit-log inspection (SA-75–SA-92) is supporting security work. It must not displace the user's primary objective: complete the Live Activity deployment in TEST first.
- No database or application changes were made during these inspections.

## Status vocabulary

- **Confirmed:** directly supported by the SQL output, screenshot, or function definition reviewed.
- **Contract reviewed:** present in the review-only Part 1/Part 2 specifications; not implemented or deployed.
- **Resolved by decision:** user-approved product decision.
- **Open:** requires a further decision, implementation, or verification.
- **Historical evidence:** reflects the inspected TEST baseline at the time of review; re-check only if the environment/schema changes.

## Findings SA-01–SA-92

| ID | Finding / evidence | Status / implication |
|---|---|---|
| SA-01 | Existing unique index on `student_activity_records(activity_id, student_id)` conflicts with multiple structured attempts per student/activity. | Confirmed migration blocker. |
| SA-02 | Two existing legacy `live_assessment` activities require compatibility; do not silently convert them. | Confirmed; see SA-D01. |
| SA-03 | Legacy `submit_student_activity` has no structured-assessment activity-type guard. | Confirmed; patch contract required. |
| SA-04 | Legacy `get_student_live_activities` does not filter out `structured_assessment`. | Confirmed; student feed boundary required. |
| SA-05 | Legacy `grade_student_activity_submission` can update assessment records and invokes the reward-point transaction path. | Confirmed; structured marking must bypass this path. |
| SA-06 | Legacy `get_student_live_assessment` has no `structured_assessment` type guard. | Confirmed; preserve legacy `live_assessment`, reject structured type. |
| SA-07 | Legacy `submit_student_assessment` has no `structured_assessment` type guard. | Confirmed; preserve legacy behaviour, reject structured type. |
| SA-08 | The legacy student-facing RPC surface needs explicit per-function role/EXECUTE review; PUBLIC execution must not be assumed safe. | Review requirement; exact grants are recorded under SA-17, SA-52 and SA-65. |
| SA-09 | Structured assessment academic marking must not write reward points or invoke legacy grading/reward functions. | Contract requirement; see SA-19 and SA-40. |
| SA-10 | Legacy and structured assessment paths need separate routing and data contracts. | Confirmed design requirement; no implementation authorized. |
| SA-11 | Legacy RPC compatibility must be retained for ordinary Live Tasks and legacy Live Assessments while structured types are excluded. | Contract requirement; test before release. |
| SA-12 | Student access-code verification is a shared authentication boundary for student services. | Confirmed dependency; verifier changes have broad impact. |
| SA-13 | Access-code expiry and lockout must be enforced server-side, not assumed from client behaviour. | Confirmed requirement; current enforcement gap detailed SA-55–SA-64. |
| SA-14 | Student identity must be derived from the verified access-code record, not from an assumed student Supabase Auth session. | Confirmed architecture requirement. |
| SA-15 | Activity type naming mismatch was resolved by adopting a separate `structured_assessment` type. | Resolved by SA-D01. |
| SA-16 | Historical preservation baseline is five scored student activity records, not three. | Confirmed; preserve all five. |
| SA-17 | `get_student_live_activities(text)` has PUBLIC EXECUTE as well as portal role grants. | Confirmed; revoke PUBLIC in a future approved patch and retain only intended portal grants. |
| SA-18 | Existing student portal identity model aligns with access-code verification and student IDs. | Confirmed architecture fit; validate all new RPCs against it. |
| SA-19 | Academic assessment marking and reward-point accounting must remain separate. | Approved contract requirement. |
| SA-20 | `class_activities` has no database constraint/trigger enforcing an allowed activity type. | Confirmed integrity gap. |
| SA-21 | Existing schedule-timezone trigger validates scheduled activity timezones; no direct structured-assessment conflict was identified. | Confirmed; preserve and regression-test. |
| SA-22 | `class_activities.activity_type` is text, has no default and no CHECK constraint. | Confirmed; explicit type validation required. |
| SA-23 | Part 1/Part 2 filtering language must distinguish legacy `live_assessment` from new `structured_assessment`. | Confirmed contract mismatch risk; align all guards/filters. |
| SA-24 | Existing `uq_student_activity_records_activity_student` index remains in Part 1 v8 and blocks multiple attempts. | Confirmed duplicate of SA-01 at migration-file level; must be reconciled. |
| SA-25 | All five existing student activity records have non-NULL activity IDs; no orphan records were found in the inspected count. | Confirmed TEST baseline. |
| SA-26 | Structured assessment attempt columns are absent from the inspected TEST baseline. | Confirmed; migration not installed. |
| SA-27 | None of the nine proposed structured-assessment tables exist in the inspected TEST baseline. | Confirmed; migration not installed. |
| SA-28 | Database fingerprint (database/user/version/IP) alone does not identify the Supabase project. | Confirmed limitation. |
| SA-29 | TEST project identity was independently verified using project ref `askhdgmjqezvwavfhqzj` and its Data API URL. | Confirmed environment evidence. |
| SA-30 | Part 1 v8 does not drop/replace the old legacy unique index with a legacy-only partial unique index. | Confirmed migration blocker. |
| SA-31 | Assessment identity FK does not enforce linked `class_activities.activity_type='structured_assessment'`. | Confirmed integrity gap; add DB-level enforcement in an approved design. |
| SA-32 | Assessment identity FK uses ON DELETE RESTRICT against parent activity. | Confirmed parent-delete protection. |
| SA-33 | Attempt child-table FKs use ON DELETE CASCADE and could erase attempt questions, answers, results and marking request history if the attempt record is deleted. | Confirmed retention risk. |
| SA-34 | Published/retired version and question mutation guards exist in the Part 1 contract. | Contract reviewed; implementation not installed. |
| SA-35 | Part 2 unused-draft deletion rules require explicit dependency-order deletion and must be reconciled with Part 1 cascade behaviour. | Contract reviewed; reconciliation required. |
| SA-36 | Archive is terminal; parent activity closes/deactivates; history is preserved; existing unexpired attempts may continue until original expiry. | Approved contract reviewed. |
| SA-37 | Resume existing unexpired attempt before availability checks; archived assessments block new attempts; server controls expiry and attempt numbering. | Approved contract reviewed. |
| SA-38 | Server-time expiry, answer revision/CAS, idempotency, lock ordering, expiry-over-manual-submit and no reward points are specified. | Approved contract reviewed. |
| SA-39 | Pending descriptive marking must not be presented as a final score; final results and archived history have defined privacy/tie-break rules. | Approved contract reviewed. |
| SA-40 | Teacher descriptive marking requires ownership, version/attempt locking, mark bounds, objective protection, server attribution/time and no reward-point writes. | Approved contract reviewed. |
| SA-41 | Completed marking/results are immutable under ordinary operations; corrections need a separate authorised audited process. Mark-request idempotency detail remains open. | Contract reviewed; open specification item. |
| SA-42 | Reporting is limited to individual student reports and concise teacher-only class summary; private teacher details and answer keys are excluded. | Approved scope freeze. |
| SA-43 | Shared Supabase client, direct-write boundaries, RPC grants, legacy compatibility, five historical records and PUBLIC feed execution require coordinated treatment. | Consolidated contract review. |
| SA-44 | Proposed legacy patch set: submit guard, feed filter, grade preflight plus post-lock guard, activity-type immutability and ACL preservation. | Contract reviewed; not implemented. |
| SA-45 | Part 1 child-table cascade rules conflict with historical retention expectations. | Confirmed; reconcile before migration. |
| SA-46 | Changing activity type after a structured assessment identity exists must be prevented. | Confirmed requirement; no current enforcement identified. |
| SA-47 | Core tables have broad PERMISSIVE authenticated RLS write policies. | Confirmed; refine for structured assessment and preserve legitimate legacy operations. |
| SA-48 | Existing student_activity_records insert policy does not fully verify referenced activity ownership/class alignment. | Confirmed policy gap. |
| SA-49 | Update policies do not adequately protect assessment-sensitive fields. | Confirmed policy gap. |
| SA-50 | Authenticated table-level privileges are broad on class_activities, student_activity_records and students. | Confirmed. |
| SA-51 | Authenticated column grants include sensitive identity, assessment and points fields. | Confirmed. |
| SA-52 | PUBLIC EXECUTE on `get_student_live_activities` was explicitly confirmed. | Confirmed; overlaps SA-17. |
| SA-53 | SECURITY DEFINER functions require a per-function owner, search_path, schema qualification and EXECUTE-grant review. | Confirmed review requirement; not every routine has been fully audited. |
| SA-54 | Existing portal calls require anon/authenticated compatibility; do not assume a separate student Auth session. | Confirmed architecture requirement. |
| SA-55 | `student_access` contains `expires_at`, `failed_attempt_count` and `locked_until`. | Confirmed schema. |
| SA-56 | No dedicated expiry/lockout indexes were found on `student_access`. | Confirmed performance finding. |
| SA-57 | Existing constraints do not enforce expiry/lockout semantics. | Confirmed. |
| SA-58 | `verify_student_access_code` ignores expiry, lockout and failed-attempt counting. | Confirmed security gap. |
| SA-59 | `student_portal_login` inherits the verifier's expiry/lockout weakness. | Confirmed. |
| SA-60 | `generate_student_access_code` renews a code for 90 days but does not reset failed-attempt count or locked_until. | Confirmed; renewal policy needs explicit decision. |
| SA-61 | Additional legacy assessment RPCs require structured-type guards. | Confirmed; detailed in SA-06 and SA-07. |
| SA-62 | Multiple student services depend on `verify_student_access_code`; changes affect the wider portal. | Confirmed dependency map. |
| SA-63 | No triggers were found on `student_access`. | Confirmed. |
| SA-64 | No other public-schema routines referencing `failed_attempt_count` or `locked_until` were found. | Confirmed within inspected public-schema routine search only. |
| SA-65 | `get_student_live_assessment` and `submit_student_assessment` grant EXECUTE to anon/authenticated and not PUBLIC. | Confirmed. |
| SA-66 | Those two legacy assessment RPCs also need structured-assessment type guards. | Confirmed. |
| SA-67 | Legacy answer-key RLS policies scope teacher access to their own activities. | Confirmed. |
| SA-68 | Direct answer-key table access is available to authenticated teachers; anon/PUBLIC have no table data privileges. | Confirmed. |
| SA-69 | The inspected TEST baseline has none of the nine structured-assessment tables. | Confirmed; overlaps SA-27. |
| SA-70 | `class_activity_answer_keys` RLS is enabled and not forced. | Confirmed. |
| SA-71 | RLS is enabled and not forced on `class_activities`, `student_activity_records` and `students`. | Confirmed. |
| SA-72 | Student ownership RLS policies were confirmed for teacher access to students in owned classes. | Confirmed. |
| SA-73 | Authenticated privileges on the students table are broad. | Confirmed; overlaps SA-50. |
| SA-74 | Authenticated column grants include sensitive student identity and credential fields. | Confirmed; overlaps SA-51. |
| SA-75 | Student login identifier has a format CHECK, UNIQUE constraint, primary key and class FK. | Confirmed. |
| SA-76 | No triggers were found on `public.students`. | Confirmed; no trigger-based audit/change hook identified. |
| SA-77 | `public.audit_log` columns are id, teacher_id, student_id, event_type, event_description, metadata and created_at. | Confirmed. |
| SA-78 | Audit log RLS is enabled/not forced; authenticated policies permit teacher-scoped INSERT and SELECT. | Confirmed policy definitions. |
| SA-79 | No authenticated/anon table-level SELECT, INSERT, UPDATE or DELETE grants were found on audit_log; postgres has full administrative privileges. | Confirmed table-level grants. |
| SA-80 | No authenticated/anon/service_role column-level data privileges were found beyond REFERENCES. | Confirmed column grants. |
| SA-81 | `public.process_class_activity_schedule()` is the only public routine found referencing audit_log. | Confirmed routine search result. |
| SA-82 | Scheduler function updates eligible scheduled/live activity statuses and inserts audit events transactionally; fixed search_path is pg_catalog, public. | Confirmed from function definition. |
| SA-83 | Only postgres has EXECUTE on `process_class_activity_schedule()`; no client role or PUBLIC grant was shown. | Confirmed routine privileges. |
| SA-84 | No triggers were found on `public.audit_log`. | Confirmed; no trigger-based immutability mechanism. |
| SA-85 | Audit log has PK plus FKs to students(id) and teacher_profiles(id), with default NO ACTION deletion behaviour. | Confirmed. |
| SA-86 | Audit log has only the primary-key index on id; no dedicated indexes on student_id, teacher_id or created_at. | Confirmed performance finding. |
| SA-87 | Audit log query grouped by event_type returned no rows; audit_log was empty at inspection time. | Confirmed TEST snapshot; does not prove scheduler never ran. |
| SA-88 | `cron.job` relation does not exist in the inspected database context. | Confirmed; pg_cron job table unavailable. |
| SA-89 | pg_cron and pg_net are available as extensions but not installed. | Confirmed extension inventory. |
| SA-90 | No other public-schema function/procedure definition statically referenced `process_class_activity_schedule()`. | Confirmed static search; dynamic/external callers remain possible. |
| SA-91 | `pg_stat_user_functions` returned no row for the scheduler function. | Confirmed statistics result; inconclusive about historical execution. |
| SA-92 | No tables were found in schemas `supabase_functions` or `net`. | Confirmed database schema inspection; does not rule out externally deployed/scheduled Edge Functions. |

## Approved decision SA-D01 — Legacy and structured assessment separation

The user explicitly approved:
1. Preserve legacy `live_assessment` as its own activity type.
2. New Structured Assessments use `structured_assessment`.
3. Preserve the two existing legacy assessment activities and their existing scored records.
4. Do not automatically convert historical activities or records.

## Environment and data-preservation facts

- Active TEST Supabase project: `temmy-smart-classroom-test`, ref `askhdgmjqezvwavfhqzj`, region Tokyo.
- Separate `temmy-smart-classroom` project: paused; represents Main/Production.
- Five existing scored `student_activity_records` were found. All have non-NULL activity_id. Preserve all five.
- Two legacy `live_assessment` activities were found: one live with two scored records and one draft with no records.
- No structured-assessment tables or attempt columns were installed in the inspected TEST baseline.
- Do not infer environment identity from the word `main` alone.

## Open actions (not authorization)

1. Reconcile Part 1 v8 unique-index migration with the existing legacy unique index.
2. Enforce structured activity-type identity and prevent unsafe type changes.
3. Reconcile child-table cascades with immutable historical retention.
4. Complete legacy RPC guards, filters, PUBLIC revoke and exact ACL review.
5. Resolve access-code expiry, lockout, failed-attempt and regeneration policy.
6. Review SECURITY DEFINER functions and direct-write/RLS boundaries as a single coherent privilege model.
7. Decide and design student identity/access-code auditing; do not put access codes or hashes in metadata.
8. Verify scheduler invocation outside SQL if scheduled activity opening/closing is a required Live Activity deployment capability.
9. Keep these supporting security tasks linked to the Live Activity deployment gate; do not let general audit expansion silently displace the deployment objective.

## Evidence and limitations

This register consolidates SQL outputs, screenshots and function definitions reviewed in the 2026-12-15 conversation plus previously recorded Part 1/Part 2 review contracts. Some findings overlap by design because they were independently confirmed at schema, migration-file, policy or RPC layers. Findings describe the inspected TEST baseline, not a guarantee about a later schema revision. No migrations or application changes were made during this review.
