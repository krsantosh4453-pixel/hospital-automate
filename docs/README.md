# Hospital Automate — Documentation Index

**Last verified:** 2026-12-02 against branch `ui/redesign-2026-10-25` at `0f33039`. Start with the synchronization report: it states what is implemented, tested, partial, mocked and deferred, with evidence.

**Current status in one line:** web, mobile and backend are functionally broad and their automated suites pass (backend 1,569 tests, web 278 Vitest + 78 Playwright, mobile 783), but the system is **NOT PRODUCTION READY**: no real-host staging, no clinical safety sign-off, no penetration test or DPDP assessment, and Twilio/SMS/WhatsApp/voice, Whisper and LLM integrations are **DEFERRED / ON HOLD**.

## Start here

| Document | What it is |
|---|---|
| [DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md](DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md) | Current status and the audit of every document (dated report) |
| [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) | Release blockers, deferred integrations, web/mobile differences, measured results |
| [PRODUCTION_READINESS_MASTER_PLAN.md](PRODUCTION_READINESS_MASTER_PLAN.md) | Task inventory and decision (status update 2026-12-02 on top) |

## Living documents (kept current; each says when it was last verified)

| Area | Document |
|---|---|
| Architecture | [ARCHITECTURE.md](ARCHITECTURE.md) — web, mobile, backend, tenancy, auth, jobs, integrations |
| Data model | [DATABASE.md](DATABASE.md) |
| API | [API_DOCUMENTATION.md](API_DOCUMENTATION.md) — conventions, workflows, generated route table; live schema at `/api/schema/` |
| Configuration | [ENVIRONMENT.md](ENVIRONMENT.md) — every environment variable, generated from the code |
| Requirements | [REQUIREMENTS_TRACEABILITY.md](REQUIREMENTS_TRACEABILITY.md) |
| Defects | [DEFECT_REGISTER.md](DEFECT_REGISTER.md) |
| Security | [SECURITY_AUDIT.md](SECURITY_AUDIT.md) (status block on top), [SECURITY_AUDIT_CHECKLIST.md](SECURITY_AUDIT_CHECKLIST.md) (sign-off template) |
| Privacy | [DPDP_COMPLIANCE.md](DPDP_COMPLIANCE.md), [PRIVACY_AND_PENTEST_PACK.md](PRIVACY_AND_PENTEST_PACK.md) |
| Clinical safety | [CLINICAL_SAFETY_REVIEW_PACK.md](CLINICAL_SAFETY_REVIEW_PACK.md), [CLINICAL_HAZARD_REGISTER.md](CLINICAL_HAZARD_REGISTER.md) — both unsigned drafts |
| Local development | [DOCKER.md](DOCKER.md) (uncommitted Docker dev stack), [MANUAL_TEST_GUIDE.md](MANUAL_TEST_GUIDE.md) (Hinglish, role-by-role checks), root [README.md](../README.md), mobile [README](../hospital-automate-mobile/README.md) |
| Deployment and operations | [DEPLOYMENT.md](DEPLOYMENT.md), [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md), [DEPLOYMENT_CHECKLIST.md](DEPLOYMENT_CHECKLIST.md), [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) (pointer), [OPERATIONS_RUNBOOK.md](OPERATIONS_RUNBOOK.md), [ROLLBACK_STRATEGY.md](ROLLBACK_STRATEGY.md), [DISASTER_RECOVERY.md](DISASTER_RECOVERY.md) (RPO/RTO are targets), [LOAD_TEST.md](LOAD_TEST.md) |

## Historical snapshots (kept as written; dated)

Each has a banner saying when it was assessed and where the current status is.

| Date | Document |
|---|---|
| 2026-10-05 | [SECURITY_AUDIT_CHECKLIST.md](SECURITY_AUDIT_CHECKLIST.md) (template part) |
| 2026-10-25 | [PRODUCTION_READINESS_AUDIT.md](PRODUCTION_READINESS_AUDIT.md), [IMPLEMENTATION_CHANGELOG.md](IMPLEMENTATION_CHANGELOG.md) |
| 2026-11-09 | [architecture/current-system.md](architecture/current-system.md), [architecture/phase-3-plan.md](architecture/phase-3-plan.md), [architecture/phase-3-rbac-decisions-plan.md](architecture/phase-3-rbac-decisions-plan.md); proposals with a 2026-12-02 status note: [architecture/target-system.md](architecture/target-system.md), [architecture/implementation-roadmap.md](architecture/implementation-roadmap.md), [architecture/risks-and-dependencies.md](architecture/risks-and-dependencies.md) |
| 2026-11-18 | [PRODUCTION_READINESS_AUDIT_2026-11-18.md](PRODUCTION_READINESS_AUDIT_2026-11-18.md) |
| 2026-11-19 | [SECURITY_HARDENING_2026-11-19.md](SECURITY_HARDENING_2026-11-19.md), [CLINICAL_WORKFLOW_VALIDATION_2026-11-19.md](CLINICAL_WORKFLOW_VALIDATION_2026-11-19.md), [DPDP_ASSESSMENT_PREP_2026-11-19.md](DPDP_ASSESSMENT_PREP_2026-11-19.md) |

### Historical reports deleted in the working tree

These 12 files are committed at `HEAD` but were deleted in the working tree before 2026-12-02 (an uncommitted change this audit did not make and did not undo). Read them with `git show HEAD:docs/<name>`:

`DOCUMENTATION_AUDIT.md` (2026-10-06), `INITIAL_AUDIT_REPORT.md` (2026-10-24), `FINAL_PRODUCTION_READINESS_REPORT.md`, `PROGRESS_LOG.md`, `TEST_REPORT.md`, `TEST_EXECUTION_REPORT.md`, `UI_REDESIGN_REPORT.md` (2026-10-25), `POST_AUDIT_RECONCILIATION_2026-11-03.md`, `RELEASE_CANDIDATE_AUDIT_2026-11-03.md`, `architecture/repository-audit.md` (2026-11-09), `STAGING_DEPLOYMENT_REPORT_2026-11-18.md`, `FINAL_PRODUCTION_ACCEPTANCE_REPORT.md` (2026-11-19).

Further evidence reports live in `../reports/` (for example `REMAINING_WORK_COMPLETION_2026-11-25.md`, `FINAL_END_TO_END_VALIDATION_AND_REMAINING_WORK.md`, `mobile-web-parity-2026-11-25.md`).

## Status vocabulary

| Status | Meaning |
|---|---|
| CURRENT AND VERIFIED | Checked against code and backed by a test or run cited in the document |
| IMPLEMENTED, NOT FULLY VERIFIED | Code exists and is wired up; not exercised end to end |
| PARTIAL | Some of it exists |
| MOCK / PLACEHOLDER | Screen or code exists but shows or stores nothing real |
| NOT IMPLEMENTED | Missing |
| DEFERRED / ON HOLD | Waiting for the owner's credentials or decision (Twilio, SMS/WhatsApp/voice, Whisper, LLM) |
| BLOCKED | Needs an external party (staging host, clinician, assessor, keystore) |
| NOT VERIFIED | Could not be checked; no claim is made |
| HISTORICAL | Describes an earlier date; kept for the record |

## Rules for editing these documents

- Describe the code as it is; cite the file, test or run.
- Write NOT VERIFIED rather than guess. Never invent test results, endpoints, fields or percentages.
- Do not rewrite a dated report; add a status note or write a new dated report.
- Regenerate the API route table with `cd backend && python scripts/generate_api_docs.py`.
