# Database

**Last verified:** 2026-12-02, branch `ui/redesign-2026-10-25` at `0f33039`. Sections 1–3 below describe the current state. Everything from "Engines (2026-10-25)" onwards is the original 2026-10-25 write-up, kept for history; where it is now wrong, a note says so.

## 1. Current state (2026-12-02)

| Item | Value | Evidence |
|---|---|---|
| Models | 133 models in 25 apps (per-app list in [ARCHITECTURE.md](ARCHITECTURE.md) §4.1) | Django app registry, testing settings |
| Migrations | 156 app migrations: abdm 1, ai_scribe 2, appointments 9, audit 4, billing 13, bloodbank 3, clinical 16, compounder 2, consent 2, doctors 10, emergency 5, encounters 5, hospital 11, hospital_services 1, ipd 4, laboratory 9, notifications 8, nurses 14, patients 17, pharmacy 8, procurement 2, reports 2, terminology 1, users 7 | `ls */migrations/0*.py` |
| Model/migration drift | None: `makemigrations --check --dry-run` → "No changes detected" | Run 2026-12-02 |
| Migrations applied from empty | Yes, on SQLite: the 2026-12-02 backend suite (1,569 tests) builds its database from all migrations | `manage.py test`, testing settings |
| PostgreSQL | CI runs the backend suite against a PostgreSQL 16 service; passed on `0f33039` (2026-12-01). Not run on PostgreSQL in this audit | GitHub Actions run 46673359047 |

### Engines

| Environment | Engine | Settings |
|---|---|---|
| Production | PostgreSQL 16 (`postgres:16-alpine` in `docker-compose.prod.yml`), `DATABASE_URL` required, `CONN_MAX_AGE=60`, statement timeout `DB_STATEMENT_TIMEOUT_MS` (default 30 000 ms) | `config/settings/production.py` |
| Development (native) | SQLite `backend/db.sqlite3` (git-ignored); `scripts/dev.sh` backs it up and migrates on start | `config/settings/development.py` |
| Development (Docker) | PostgreSQL 16 in the `hms-dev` compose project when `DATABASE_URL` is set; **uncommitted on 2026-12-02** | [DOCKER.md](DOCKER.md) |
| Tests | SQLite in memory; PostgreSQL when `TEST_DATABASE_URL` is set (row-lock tests need it; `REQUIRE_ROW_LOCK_TESTS=1` fails instead of skipping) | `config/settings/testing.py` |
| Playwright E2E | SQLite file `backend/e2e.sqlite3` (deleted and recreated by the E2E run) | `config/settings/e2e.py` |

### Data-model gaps listed in 2026-10-25, now closed in code

| Gap (2026-10-25) | Now |
|---|---|
| No emergency contacts or payer on Patient | `Patient.emergency_contact_name/_relation/_phone`, `payer_type`, `payer_name` |
| No structured complaint, history, examination | `ClinicalNote.chief_complaint`, `history_of_present_illness`, `examination` (and further sections) |
| No ICD-10 terminology table | `terminology.ICD10Code` (~190 common codes loaded when empty; `load_icd10` for a full release) |
| No proxy-access model | `patients.ProxyAccess` (family / caregiver view-only access) |
| No advance-payment model | `billing.AdvanceAccount`, `billing.AdvanceTransaction` (append-only ledger) |

### Tables added since 2026-10-25 (selection)

Laboratory reference ranges and result rejections (`laboratory/0008` onwards), radiology `ImagingStudy`, PRN limits on `MAR` (`nurses/0014`), price list `ServicePrice` and `InvoiceWaiver`, the 13 procurement models, the 11 `hospital_services` models, `consent.DataRightsRequest`, `users.DeviceSession` and `PlatformStaff`, `hospital.RoleModuleRestriction`, `abdm.ABHALink`, `clinical.MedicalCertificate`, `Referral`, `Immunization`, `PrescriptionRevision`, `pharmacy.SaleReturn`. "Entered in error" columns were added to patients and clinical records (records are never erased). The UHID is unique per hospital ignoring case (`patients/0011`).

### Operational commands that touch data

All are dry-run or report-only by default unless noted. **None was run on a real database in this audit.**

| Command | Effect |
|---|---|
| `report_duplicate_uhids` | Read only; must be clean before `patients/0011` can apply |
| `assign_tenant_hospital [--apply]` | Reports rows the tenancy backfill could not assign; `--apply` assigns unambiguous ones (audited) |
| `assign_missing_uhids` | Assigns UHIDs where missing (read the command help first) |
| `attribute_nursing_records [--apply]` | Attributes old nursing records to the nurse named in the audit log |
| `report_duplicate_bookings`, `close_stale_queue_tokens` | Booking report; closes old queue tokens |
| `load_icd10 <file>` | Loads an ICD-10-CM release |
| `seed_demo --password …` | Synthetic demo hospital; refuses to run unless `DEBUG=True` |

---

## Engines (2026-10-25, historical)


| Environment | Engine | Settings |
|---|---|---|
| Production | PostgreSQL 16 (`postgres:16-alpine` in compose), `DATABASE_URL`, `CONN_MAX_AGE=60` | `config/settings/production.py` |
| Development | SQLite `backend/db.sqlite3` (not tracked in git) | `config/settings/development.py` |
| Tests | SQLite in memory | `config/settings/testing.py` |

Verification on 2026-10-25:

- All 114 migrations applied to an empty PostgreSQL 16 database.
- The 17 migrations added in this work reversed and re-applied cleanly.
- The full test suite (217 tests) passed on PostgreSQL 16 as well as SQLite.

Timestamps are timezone-aware (`USE_TZ=True`, stored in UTC). Money uses `DecimalField` (2 decimal places) and is computed with Python `Decimal` (`ROUND_HALF_UP`).

## Tenancy model

Every row that a hospital owns can be traced to exactly one `hospital.Hospital`, either directly or through a foreign-key chain. The chain is resolved by `users.viewsets.resolve_hospital_lookup`, for example:

| Model | Owning path |
|---|---|
| Visit, Appointment, Admission, Invoice, LabTest, Medicine, Prescription … | `hospital_id` |
| VitalSign, Diagnosis, ClinicalNote, ServiceOrder | `visit__hospital_id` |
| PrescriptionItem | `prescription__hospital_id` |
| InvoiceItem, Payment | `invoice__hospital_id` |
| BedAllocation, DischargePlan / Summary / Note | `admission__hospital_id` |
| Room, Bed | `ward__hospital_id`, `room__ward__hospital_id` |
| MARAdministration | `mar__hospital_id` |
| AIConsultationDraft, ConversationTranscript | `consultation__hospital_id` |

`patients.Patient` is a shared identity. A patient appears to a hospital that registered them, or where they hold an active `PatientHospital` membership (which also carries the hospital's UHID). The patient record is never used to decide which hospital owns clinical data.

Models with no path to a hospital get no rows, because scoping fails closed. Platform reference data (prompt templates, extraction schemas, report templates) is explicitly global.

### Hospital columns added in this work (with backfill)

| Model | Backfill rule (migration `clinical/0005_backfill_tenant_hospital`) |
|---|---|
| clinical.MedicalRecord | the visit's hospital, else the patient's registering hospital |
| billing.InsuranceClaim | the invoice's hospital, else the patient's registering hospital |
| clinical.Allergy, notifications.Consent, audit.AIInteraction, patients.PatientDocument | the patient's registering hospital (`Patient.hospital`) |
| audit.AuditLog | left empty; historic rows had no hospital context and are visible only to platform admins |

Rows whose patient has no registering hospital stay NULL, and hospital staff can't see them. **Manual action:** after deploying, run the report and assign what is left:

```bash
python manage.py assign_tenant_hospital            # report per model, changes nothing
python manage.py assign_tenant_hospital --apply    # assign rows with exactly one candidate
python manage.py assign_tenant_hospital --model clinical.Allergy --ids 4 9 --hospital 2
```

`--apply` uses the visit or invoice hospital, then the patient's registering hospital, then the patient's only active hospital registration. Rows with no candidate or several are listed for a manual decision; a manual assignment is refused unless the patient is registered at that hospital. Every assignment writes a `tenancy.assign_hospital` audit row.

## Integrity constraints added

| Constraint | Table |
|---|---|
| `invoice_discount_non_negative`, `invoice_total_non_negative` | billing_invoice |
| `invoiceitem_price_non_negative`, `invoiceitem_tax_rate_range` (0–100) | billing_invoiceitem |
| `payment_amount_positive`, `payment_unique_idempotency_key` (per invoice, when set) | billing_payment |
| `doctor_unique_user_per_hospital` | doctors_doctor |
| Payment → invoice is `PROTECT` (invoices with payments cannot be deleted) | billing_payment |

## New tables and columns

| Migration | Change |
|---|---|
| `consent/0001_initial` | `ConsentRecord`, `RecordShare`, `RecordShareAccess` |
| `notifications/0006` | `NotificationDelivery` (one row per channel attempt) |
| `billing/0006` | Payment: `kind` (payment / refund), `receipt_number`, `reference`, `idempotency_key`, `received_by` |
| `doctors/0006` | `Doctor.user` (login link) |
| `doctors/0007` | Links doctors to logins only on an unambiguous match: one active user with that email, who is an active Doctor member of the same hospital |
| `ai_scribe/0002` | `ConsultationSession.recording_consent_at` / `_by` |
| `audit/0003` | `AuditLog.hospital`, `ip_address`; AIInteraction hospital; ordering |
| `clinical/0006` | `Diagnosis.recorded_by` |
| `hospital/0005`, `0006` | Hospital `code`, `hospital_type`; Department `code`, `head` |
| `nurses/0005` | MAR dose `Scheduled` and `Excluded` states; `is_prn`; `recorded_by` |
| `nurses/0006` | Data fix: doses marked Administered with no administration time (never given) are set back to Scheduled. Rows with a time are unchanged. |

All schema migrations reverse automatically. Data migrations reverse as no-ops, and no migration deletes rows.

## Concurrency

- **Stock:** `UPDATE … WHERE quantity >= n` (atomic, so stock can't be oversold); a ledger row is written in the same transaction.
- **Payments:** the invoice row is locked (`SELECT … FOR UPDATE`) before the balance check, so concurrent payments can't both pass.
- **Beds:** the bed row is locked on allocation.

## Known data-model gaps (2026-10-25, historical)

> **Superseded 2026-12-02:** every gap in the next sentence now exists in code; see "Data-model gaps listed in 2026-10-25, now closed in code" above.

See `KNOWN_LIMITATIONS.md`. Gaps include: no emergency contacts or payer entities on Patient; no structured complaint, history or examination; no ICD-10 terminology table; no proxy-access model; no advance-payment model.
