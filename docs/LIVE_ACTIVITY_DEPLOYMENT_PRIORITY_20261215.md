# Live Activity Deployment — Priority Tracker (TEST First)

**Updated:** 2026-12-15  
**Repository:** `oyeleketemitope787-sys/temmy-smart-classroom-test`  
**Documentation branch:** `docs/live-activity-deployment-and-security-register-2026-12-15`  
**Priority:** P0 — Complete Live Activity deployment before expanding unrelated platform work.  
**Scope:** Live Activity Builder / Live Activities deployment in TEST, including readiness work and any Structured Assessment integration that is part of that release.  
**Safety:** Documentation-only update. No database writes, migrations, application source edits, configuration changes, production edits or deployment were performed.

## User's priority and direction

The user's explicit direction is that completing deployment of Live Activity is the primary objective. Security findings must be documented and tracked in the repository, but supporting review must not repeatedly displace the deployment work.

The working order is:

1. Resume and complete the Live Activity deployment workstream in TEST.
2. Resolve only security findings that are actual blockers for the specific release.
3. Keep all other findings in the consolidated security register for planned follow-up.
4. Obtain explicit approval before implementation, database migration, or deployment actions.

## Environment guardrails

- Active TEST Supabase project: `temmy-smart-classroom-test`, project ref `askhdgmjqezvwavfhqzj`, Tokyo.
- Separate `temmy-smart-classroom` Supabase project is paused and represents Main/Production.
- Verify the target project reference and app configuration immediately before any future write or deployment action.
- Do not infer TEST/Production from a branch label alone.
- Do not modify Main/Production as part of TEST completion.
- The user's request to document findings does not authorize migrations, application-code edits, commits to deployment branches, or deployment.

## Current documented work context

The recent Live Activities work included prototype changes to:
- `prototypes/live-activities.js`
- `prototypes/live-activities-prototype.html`

The user reported adding the Activity Readiness Checklist identified as `LA-BUILDER-19`, including preview-review confirmation logic using:
- `updatePreviewReviewConfirmation(activity = getSelectedActivity())`
- `invalidatePreviewReview(activity = getSelectedActivity())`

A design-decision document was previously referenced as:
- `docs/LIVE_ACTIVITIES_DESIGN_DECISIONS_20261203.md`

These are conversation-history references. Their current repository contents and deployment status have not yet been re-verified in this documentation pass. Do not mark them deployed based only on prototype work.

## Deployment tracker

| ID | Work item | Current status | Evidence needed / next action |
|---|---|---|---|
| LA-DEP-01 | Re-establish exact active TEST branch, current HEAD and working-tree state for Live Activities. | Open — not re-verified in this pass. | Inspect current branch/commit and repository files before code work. |
| LA-DEP-02 | Reconcile Activity Readiness Checklist LA-BUILDER-19 with the approved design decisions. | In progress historically; current state unverified. | Inspect the exact checklist and design-decision document; record each item as implemented, pending or blocked. |
| LA-DEP-03 | Verify preview-review confirmation and invalidation logic in source. | Reported implemented in prototype; not re-verified. | Inspect both prototype files and test stale-preview invalidation paths. |
| LA-DEP-04 | Complete the Live Activity readiness checklist. | Open. | Convert every checklist item into a testable pass/fail condition with evidence. |
| LA-DEP-05 | Verify teacher create/edit/preview/launch/lifecycle workflows. | Open — acceptance evidence not recorded here. | Execute approved TEST-only acceptance tests when safe and authorized. |
| LA-DEP-06 | Verify student activity list, launch notification and attempt/start behaviour where applicable. | Open. | Test in the approved TEST environment with safe test identities. |
| LA-DEP-07 | Verify scheduling/open/close behaviour if the release depends on automatic scheduling. | Open. | Scheduler invocation is not established by current SQL review (SA-81–SA-92). Verify external invocation or document manual lifecycle behaviour. |
| LA-DEP-08 | Verify legacy Live Task and legacy `live_assessment` compatibility. | Open release gate. | Preserve existing flows and historical records; see SA-D01 and SA-02/SA-16. |
| LA-DEP-09 | Verify Structured Assessment integration only if included in this Live Activity release. | Scope decision needed from existing approved requirements; do not broaden release. | Apply the SA-01–SA-74 blockers that affect the selected release scope. |
| LA-DEP-10 | Run regression and security acceptance tests for release-critical flows. | Open. | Maintain dated test evidence, expected/actual results and environment identity. |
| LA-DEP-11 | Review final TEST deployment diff and target. | Not started in this pass. | Verify exact branch, commit, build output and deployment destination. |
| LA-DEP-12 | Obtain explicit user release approval. | Pending. | Do not deploy until all release gates pass and the user explicitly approves. |

## Release-blocker triage rule

Do not treat all SA-01–SA-92 findings as automatic blockers for every Live Activity release. Map each finding to the actual code paths and data surfaces included in the release.

**Must block a release when applicable:**
- A legacy RPC can read, write, grade or expose data for the new structured assessment type.
- A migration can violate the existing one-record-per-activity unique index or erase historical attempts/results.
- Direct table grants or RLS policies let a client bypass trusted assessment RPCs.
- Student identity/authentication checks allow cross-student access or ignore required expiry/lockout rules for the affected flow.
- Academic marking can alter reward points or leak answer keys.
- Scheduled lifecycle behaviour is advertised but no reliable scheduler/invocation mechanism is present.
- Existing Live Task / legacy Live Assessment behaviour or historical records would be broken.

**May be tracked as follow-up when not required by the selected release:**
- Audit-log indexing and audit-history retention enhancements.
- General student identity change auditing, provided no affected sensitive operation is being shipped without required audit controls.
- Broader reporting or unrelated marketplace work.
- Unrelated cleanup not necessary for the release.

Any decision to defer a security finding must record why it does not affect the release scope and who approved the residual risk.

## Structured Assessment compatibility guardrails

If Structured Assessments are part of this release:
- New activity type is `structured_assessment`; legacy `live_assessment` remains separate.
- Preserve the two legacy assessment activities and all five historical scored records.
- Resolve SA-01/SA-24/SA-30 before supporting multiple attempts.
- Resolve SA-31/SA-46 activity-type integrity.
- Resolve SA-33/SA-45 cascade/retention conflict.
- Implement and verify the legacy RPC guards/filters and privilege boundaries in SA-03–SA-11, SA-17, SA-23, SA-43–SA-54, SA-61 and SA-65–SA-66.
- Preserve the approved attempt, timer, idempotency, marking, archive, report and no-reward-points contracts.

## Next working session — required sequence

1. Inspect the active TEST repository branch and exact current Live Activity files; do not assume the documentation branch is the implementation branch.
2. Fetch and review `docs/LIVE_ACTIVITIES_DESIGN_DECISIONS_20261203.md` and the LA-BUILDER-19 checklist if present.
3. Produce a concise remaining-work list sorted by deployment blockers, not by general security topics.
4. Resume the first incomplete Live Activity task.
5. Update this tracker with actual evidence after each completed task.
6. Keep SA-01–SA-92 in `SECURITY_FINDINGS_REGISTER_SA01-SA92_20261215.md`; link only release-relevant findings to the deployment checklist.

## Definition of done

Live Activity is ready for TEST release only when:
- The correct TEST branch and Supabase project are independently verified.
- The LA-BUILDER-19 readiness items are reconciled and passed.
- Teacher and student workflows pass their applicable acceptance tests.
- Existing Live Task and legacy Live Assessment flows remain intact.
- Any included Structured Assessment paths pass their specific schema/RPC/RLS/security gates.
- No unresolved release-blocking issue remains.
- The exact TEST deployment diff and result are recorded.
- The user explicitly approves the deployment.

**Current release state: NOT DECLARED COMPLETE.** This is a documentation checkpoint, not a deployment approval or claim that current code is failing.
