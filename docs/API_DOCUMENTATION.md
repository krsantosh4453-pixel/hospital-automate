# API Documentation

**Last verified:** 2026-12-02 (branch `ui/redesign-2026-10-25`, `0f33039`). The route table was regenerated from code on that date; the conventions and workflow sections were checked against the code where noted. Behaviour of individual endpoints beyond what tests cover is NOT VERIFIED here.

Base path: `/api/v1/` (since 2026-11-09). The same endpoints are still served at `/api/` for the web app until it moves; both prefixes run the same views, rate limits and access rules. Interactive schema: `/api/schema/` (OpenAPI 3, documents `/api/v1/` only), `/api/docs/` (Swagger), `/api/redoc/`. Paths below are written with the `/api/` prefix; add `v1/` for new clients. Cookie-mode (browser) clients must stay on `/api/` for now: the refresh cookie's path is `/api/auth/`, so a browser does not send it to `/api/v1/auth/token/refresh/`. Bearer-token clients (mobile) are unaffected.

The route table at the end is generated from the live URL configuration:

```
cd backend && python scripts/generate_api_docs.py
```

## Conventions

### Authentication

- Staff sign in with `POST /api/auth/staff/login/` (username or email plus password). This is refused when `STAFF_LOGIN_REQUIRE_OTP` is on, which is the production default.
- With OTP: `POST /api/auth/staff/login/otp/start/` returns `challenge`. Then call `POST .../otp/verify/` with `{challenge, otp}` (or `.../otp/resend/` with `{challenge}`). The challenge is signed, lasts 10 minutes and signs in **once** (Phase 3); five wrong codes lock OTP sign-in for that account for 15 minutes.
- **Sessions (Phase 3).** Every sign-in creates a device session; tokens carry its id (`sid`) and no roles or hospitals (authorisation always reads the database). Sign-in bodies may add `device_id`, `platform` (`web`, `android`, `ios`, `other`) and `app_version`.
  - `POST /api/auth/token/refresh/` rotates the refresh token. It is refused (401) for a signed-out session, an inactive account, inactive staff or a revoked family-access grant. Only the session's newest refresh token works; presenting an already rotated one more than 30 seconds later signs that session out (treated as a stolen token). A refused cookie-mode refresh clears the cookies.
  - `GET /api/auth/sessions/` lists the caller's signed-in devices (`current` marks this one); `POST /api/auth/sessions/{id}/revoke/` signs one out; `POST /api/auth/logout-all/` signs out everywhere. A signed-out device's access token is refused on its next request.
  - Logout, password reset and removing a person's last hospital membership also sign sessions out.
  - Tokens issued before 2026-11-09 carry no `sid` and keep working until they expire (at most one refresh lifetime).
- **`GET /api/auth/me/contexts/`** returns `account_type`, `platform_role` and `contexts`: for staff one entry per active membership in an active hospital with `role`, `department`, `permissions` (`<Module>.<Action>`, after the hospital's restrictions) and `restricted_modules`; for patients and family access the hospitals they are registered at. Send the chosen hospital as `X-Hospital-ID`.
- **Platform staff** (`PlatformStaff`: `platform_admin`, `platform_support`) hold platform permissions only (hospital list, delete, OTP log, report templates); they see no patient data without a hospital membership. Every active superuser has a `platform_admin` row.
- Patients sign in with `/api/auth/patient/otp/*`, `/api/auth/patient/email-otp/*`, `/api/auth/patient/login/` (verified email plus password) or Google.
- Responses carry JWT `access` and `refresh` tokens (refresh rotated and blacklisted on logout). Lifetimes: 15 minutes / 7 days in development and test settings; **10 minutes / 1 day in production**, signed with RS256 (`config/settings/production.py`). Bearer clients send `Authorization: Bearer <access>`; the web app uses httpOnly cookies (`X-Auth-Mode: cookie`) with a CSRF token on writes.
- Five failed passwords lock the account for 15 minutes (HTTP 429).
- Password reset: `POST /api/auth/password/reset/ {username}`, then `POST /api/auth/password/reset/confirm/ {username, code, new_password}`. Reset revokes all refresh tokens.
- There is no bare `/api/auth/token/` obtain endpoint.

### Acting hospital

Every staff request acts in one hospital, taken from (in order):

1. `?hospital=<id>`
2. a `hospital` field in the body
3. the `X-Hospital-ID` header, which the frontend sends for the hospital selected in the switcher.

Requests for a hospital you are not an active member of get 403. Without any of these, lists cover all your hospitals.

Roles are those of your membership in the acting hospital. A role held elsewhere grants nothing.

### Errors

```json
{"error": true, "status_code": 400, "message": "field: reason", "details": {"field": ["reason"]}}
```

Status codes:

- **400** validation
- **401** not signed in
- **403** not allowed (role or hospital)
- **404** not found or not in your hospital; Hospital B's ids look like 404s to Hospital A
- **405** operation not offered (e.g. editing a payment)
- **429** rate-limited or locked
- **503** dependency not configured (AI provider, SMS)

### Pagination

List endpoints return `{count, next, previous, results}` with 50 items per page; use `?page=`.

### Money

Amounts are decimal strings with two places (`"607.99"`). The server computes every total, tax amount, status and balance; values sent by a client are ignored.

### Idempotency

`POST /api/billing/payments/` accepts an `Idempotency-Key` header or an `idempotency_key` field. Repeating a key returns the original payment with status 200 and does not charge again.

`POST /api/appointments/book/` (patient self-booking) accepts an `Idempotency-Key` header (up to 80 characters, unique per patient). Repeating the request with the same key returns the first booking with status 200 instead of booking again, even after the slot time or the upcoming-booking limit would now refuse it. The same key sent for a different doctor, date or time is refused with 409. Two patients asking for one free slot at the same moment get one 201 and one 409 (the doctor row is locked during booking). A key longer than 80 characters is refused with 400. A key stays bound to its booking after cancellation: replaying it returns the cancelled booking, so a new booking needs a new key.

### Clinical records and roles (RBAC decisions, 2026-11-09)

- The hospital **Admin and Hospital Manager read** clinical records and write none (vitals, allergies, notes, diagnoses, procedures, medical records, prescriptions, service orders, immunisations, certificates, referrals). Doctors write; nurses write vitals, allergies, service orders, medical records, immunisations and nursing records.
- **Clinical notes** are always in the signed-in doctor's name. Notes and diagnoses are drafts until `POST /api/clinical/{clinical-notes|diagnoses}/{id}/sign/` by their author; a signed record refuses edits with 409 and is corrected by a new record with `amends: <id>` (same patient).
- **Prescriptions:** only the prescriber changes theirs; each change keeps the previous version (`GET /api/clinical/prescriptions/{id}/revisions/`). Paper transcription and verification are Pharmacist only; the pharmacy changes only its own transcriptions.
- **Doctor verification:** `POST /api/doctors/{id}/verify-registration/ {registration_council}` by the hospital Admin. With `require_verified_doctors` on the hospital (Admin only), unverified doctors cannot sign or prescribe (403).
- **Staff roles:** a Hospital Manager assigns every role except Admin and Hospital Manager, and cannot change another Manager.
- **Security:** `GET /api/hospital/security-overview/` (hospital Admin, read only) returns `staff`, `sessions`, `sign_in_history`, `restricted_modules`, `alerts` and `settings` for that hospital only. `GET /api/auth/security-settings/` (server configuration) is for platform staff.

### Appointment slots (Decision G, 2026-11-09)

A doctor's 15-minute slot takes **one patient** unless an Admin or Hospital Manager raises the doctor's `slot_capacity` (1–20, `PATCH /api/doctors/{id}/`) for group or shared consultations. Every active booking (Scheduled, Checked In, In Consultation) holds a numbered place, `slot_seat` (read only). A full slot is refused with 400 on staff create, edit, reschedule or reactivation, and 409 on patient self-booking. Cancelling frees the place. `GET /api/appointments/booking-options/` returns `capacity` and `remaining` for each slot. Slots shared before this change keep all their bookings; `python manage.py report_duplicate_bookings` lists them. Lowering a capacity keeps existing bookings and refuses new ones until the slot is below it. A No Show booking whose queue token is put back takes a free place again, or stays No Show if the slot has filled.

### Audit

Every create, update and delete through the scoped viewsets writes an `AuditLog` row with the user, hospital, action, object and, for updates, old → new values. Sign-ins, password resets, document downloads, consent changes, payments and refunds, and AI approvals are also audited.

## Workflow endpoints

| Workflow | Calls |
|---|---|
| Register → appointment → queue | `POST /api/patients/`, `POST /api/appointments/`, `POST /api/encounters/queue-tokens/issue/ {appointment}` (creates visit and token) |
| Consultation | `POST /api/clinical/vitals/`, `/diagnoses/` (records clinician), `/prescriptions/` (with `items`) |
| AI scribe | `POST /api/ai/consultation-sessions/`, then `{id}/start_recording/ {patient_consent: true}`, `{id}/stop_recording/` (multipart audio) and `{id}/transcribe/`. A draft is created; then `POST /api/ai/drafts/{id}/generate/` and `{id}/approve/`. Only a doctor linked to the login at that hospital can approve; drafts are labelled "AI Draft — Pending Review" until then. |
| Lab | `POST /api/laboratory/`, then `{id}/collect_sample/` (lab or nurse), `dispatch_sample/`, `receive_sample/`, `start_processing/`, `enter_result/ {result_text}`, `verify_result/` and `release_result/` (lab staff only). Since 2026-11-21: values are flagged by the server against `/api/laboratory/reference-ranges/`; `GET /api/laboratory/critical-results/` and `POST {id}/acknowledge_critical/ {note}` (doctor); since 2026-11-23 `POST {id}/reject_result/ {reason}` sends an unreleased result back to processing |
| Pharmacy | `POST /api/pharmacy-sales/ {medicine, quantity, prescription?}`. The price comes from the medicine record; expired batches are refused; the stock ledger is written. |
| IPD | `POST /api/ipd/admissions/`, `{id}/allocate_bed/ {bed_id}`, `initiate_discharge/`, `POST /api/ipd/discharge-summaries/`, `{id}/finalize/` (linked doctor), then `admissions/{id}/complete_discharge/` (requires a finalized summary) |
| MAR | `POST /api/nurses/mar/{id}/generate_schedule/`, `GET /api/nurses/mar/due_medications/?hospital=`; per dose `POST /api/nurses/mar-administrations/{id}/administer/`, `hold/`, `refuse/`, `mark_missed/` or `exclude/ {reason}`; PRN doses `POST /api/nurses/mar/{id}/prn/` |
| Billing | `POST /api/billing/invoices/ {patient, discount, items_data}`, `POST /api/billing/payments/`, `POST /api/billing/invoices/{id}/refund/ {amount, reason}`, `.../cancel/` |
| Consent | `GET/POST /api/consent/records/`, `{id}/revoke/`; `GET/POST /api/consent/shares/`, `{id}/revoke/`, `{id}/access-log/`, `shares/received/`, `{id}/records/` (recipient clinical staff) |
| Communication consent | `POST /api/notifications/consents/grant/ {purpose}`, `revoke/`, `GET check/?purpose=`; delivery log `GET /api/notifications/deliveries/` |
| Staff administration | `GET /api/users/`, `POST /api/users/invite/` (Admin or Hospital Manager; accepting a Doctor or Nurse invite creates or links the Doctor/Nurse profile), `POST /api/users/{user_id}/invite/` (resend), `PATCH /api/users/{user_id}/membership/`. The self-registration and `approve/` flow was removed on 2026-10-28 (defect R-04) |
| Documents | `POST /api/documents/patient/{id}/upload/` (content-type checked); `GET /api/documents/{id}/download/` (audited) |

## Route table

The permission column shows the viewset's class-level permissions. Several actions override them in code (for example, lab result actions require `IsLabStaff`), and hospital scoping applies on top.

Regenerated 2026-12-02 from the URL configuration at `0f33039` with `backend/scripts/generate_api_docs.py`, keeping only the `/api/` copies; every `/api/...` API route below is also served at `/api/v1/...` (474 mirrored routes). 480 routes are listed (`/api/` routes plus `/health/*` and the schema/docs pages). The previous table (2026-11-09) listed 320 routes; 161 were missing and `/api/users/{user_id}/approve/` no longer exists.

| Path | Methods | View | Permission classes |
|---|---|---|---|
| `/api/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/abdm/abha/confirm-otp/` | POST | abdm.ConfirmOTPView | CanLinkABHA |
| `/api/abdm/abha/links/` | GET | abdm.LinkListView | CanLinkABHA |
| `/api/abdm/abha/request-otp/` | POST | abdm.RequestOTPView | CanLinkABHA |
| `/api/abdm/status/` | GET | abdm.StatusView | CanLinkABHA |
| `/api/ai/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/ai/capabilities/` | GET | ai_scribe.AICapabilitiesView | IsClinicalStaff |
| `/api/ai/consultation-sessions/` | GET, POST | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/consultation-sessions/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/consultation-sessions/{pk}/start_recording/` | POST | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/consultation-sessions/{pk}/stop_recording/` | POST | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/consultation-sessions/{pk}/transcribe/` | POST | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/consultation-sessions/{pk}/upload_audio/` | POST | ai_scribe.ConsultationSessionViewSet | IsClinicalStaff |
| `/api/ai/discharge/admissions/` | GET, POST | ai_advanced.DischargeDraftViewSet | IsDoctor |
| `/api/ai/discharge/admissions/{pk}/` | DELETE, GET, PATCH, PUT | ai_advanced.DischargeDraftViewSet | IsDoctor |
| `/api/ai/discharge/admissions/{pk}/draft-review/` | POST | ai_advanced.DischargeDraftViewSet | IsDoctor |
| `/api/ai/discharge/admissions/{pk}/draft/` | POST | ai_advanced.DischargeDraftViewSet | IsDoctor |
| `/api/ai/drafts/` | GET, POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/approve/` | POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/generate/` | POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/regenerate/` | POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/reject/` | POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/drafts/{pk}/review/` | POST | ai_scribe.AIConsultationDraftViewSet | IsDoctor |
| `/api/ai/prompts/` | GET, POST | ai_scribe.AIPromptTemplateViewSet | IsDoctor |
| `/api/ai/prompts/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.AIPromptTemplateViewSet | IsDoctor |
| `/api/ai/reviews/` | GET, POST | ai_scribe.DoctorReviewViewSet | IsClinicalStaff |
| `/api/ai/reviews/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.DoctorReviewViewSet | IsClinicalStaff |
| `/api/ai/schemas/` | GET, POST | ai_scribe.ClinicalExtractionSchemaViewSet | IsDoctor |
| `/api/ai/schemas/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.ClinicalExtractionSchemaViewSet | IsDoctor |
| `/api/ai/transcripts/` | GET, POST | ai_scribe.ConversationTranscriptViewSet | IsClinicalStaff |
| `/api/ai/transcripts/{pk}/` | DELETE, GET, PATCH, PUT | ai_scribe.ConversationTranscriptViewSet | IsClinicalStaff |
| `/api/appointments/` | GET, POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/book/` | POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/booking-options/` | GET | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/{pk}/` | DELETE, GET, PATCH, PUT | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/{pk}/cancel/` | POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/{pk}/reschedule/` | POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/{pk}/self-cancel/` | POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/appointments/{pk}/self-reschedule/` | POST | appointments.AppointmentViewSet | OperandHolder |
| `/api/audit/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/audit/ai-interactions/` | GET | audit.AIInteractionViewSet | OperandHolder |
| `/api/audit/ai-interactions/{pk}/` | GET | audit.AIInteractionViewSet | OperandHolder |
| `/api/audit/audit-logs/` | GET | audit.AuditLogViewSet | IsAdmin |
| `/api/audit/audit-logs/{pk}/` | GET | audit.AuditLogViewSet | IsAdmin |
| `/api/audit/break-glass/` | GET, POST | audit.BreakGlassAccessViewSet | IsAuthenticated, IsStaffUser |
| `/api/audit/break-glass/{pk}/` | GET | audit.BreakGlassAccessViewSet | IsAuthenticated, IsStaffUser |
| `/api/audit/break-glass/{pk}/end/` | POST | audit.BreakGlassAccessViewSet | IsAuthenticated, IsStaffUser |
| `/api/audit/break-glass/{pk}/review/` | POST | audit.BreakGlassAccessViewSet | IsAuthenticated, IsStaffUser |
| `/api/auth/csrf/` | GET | config.csrf_token | AllowAny |
| `/api/auth/dev/login/` | GET, POST | users.dev_login | AllowAny |
| `/api/auth/google/` | POST | users.google_login | AllowAny |
| `/api/auth/logout-all/` | POST | users.logout_all | IsAuthenticated |
| `/api/auth/me/contexts/` | GET | users.me_contexts | IsAuthenticated |
| `/api/auth/password/reset/` | POST | users.staff_password_reset_request | AllowAny |
| `/api/auth/password/reset/confirm/` | POST | users.staff_password_reset_confirm | AllowAny |
| `/api/auth/patient/email-otp/request/` | POST | users.patient_email_otp_request | AllowAny |
| `/api/auth/patient/email-otp/verify/` | POST | users.patient_email_otp_verify | AllowAny |
| `/api/auth/patient/family-access/` | GET, POST | users.family_access | IsAuthenticated |
| `/api/auth/patient/family-access/{grant_id}/revoke/` | POST | users.revoke_family_access | IsAuthenticated |
| `/api/auth/patient/hospitals/` | GET | users.patient_hospitals | AllowAny |
| `/api/auth/patient/hospitals/join/` | POST | users.patient_join_hospital | IsAuthenticated |
| `/api/auth/patient/login/` | POST | users.patient_email_login | AllowAny |
| `/api/auth/patient/me/` | GET | users.patient_me | IsAuthenticated |
| `/api/auth/patient/otp/request/` | POST | users.patient_otp_request | AllowAny |
| `/api/auth/patient/otp/verify/` | POST | users.patient_otp_verify | AllowAny |
| `/api/auth/patient/token/` | POST | users.patient_token_login | AllowAny |
| `/api/auth/proxy/login/` | POST | users.proxy_login | AllowAny |
| `/api/auth/proxy/otp/request/` | POST | users.proxy_otp_request | AllowAny |
| `/api/auth/proxy/otp/verify/` | POST | users.proxy_otp_verify | AllowAny |
| `/api/auth/register/` | POST | users.register_account | AllowAny |
| `/api/auth/security-settings/` | GET | users.security_settings | HasPlatformPermission[platform.security.view] |
| `/api/auth/sessions/` | GET | users.session_list | IsAuthenticated |
| `/api/auth/sessions/{session_id}/revoke/` | POST | users.session_revoke | IsAuthenticated |
| `/api/auth/staff/invite/{uidb64}/{token}/` | GET, POST | users.accept_staff_invite | AllowAny |
| `/api/auth/staff/login/` | POST | users.staff_login | AllowAny |
| `/api/auth/staff/login/options/` | GET | users.staff_login_options | AllowAny |
| `/api/auth/staff/login/otp/resend/` | POST | users.staff_otp_resend | AllowAny |
| `/api/auth/staff/login/otp/start/` | POST | users.staff_login_start_otp | AllowAny |
| `/api/auth/staff/login/otp/verify/` | POST | users.staff_otp_verify | AllowAny |
| `/api/auth/staff/logout/` | POST | users.staff_logout | AllowAny |
| `/api/auth/staff/me/` | GET | users.staff_me | IsAuthenticated |
| `/api/auth/token/refresh/` | POST | config.CookieTokenRefreshView | — |
| `/api/auth/token/verify/` | POST | rest_framework_simplejwt.TokenVerifyView | — |
| `/api/billing/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/billing/advances/` | GET, POST | billing.AdvanceAccountViewSet | OperandHolder |
| `/api/billing/advances/deposit/` | POST | billing.AdvanceAccountViewSet | OperandHolder |
| `/api/billing/advances/{pk}/` | DELETE, GET, PATCH, PUT | billing.AdvanceAccountViewSet | OperandHolder |
| `/api/billing/advances/{pk}/refund/` | POST | billing.AdvanceAccountViewSet | OperandHolder |
| `/api/billing/insurance-claims/` | GET, POST | billing.InsuranceClaimViewSet | OperandHolder |
| `/api/billing/insurance-claims/{pk}/` | DELETE, GET, PATCH, PUT | billing.InsuranceClaimViewSet | OperandHolder |
| `/api/billing/invoice-items/` | GET, POST | billing.InvoiceItemViewSet | OperandHolder |
| `/api/billing/invoice-items/{pk}/` | DELETE, GET, PATCH, PUT | billing.InvoiceItemViewSet | OperandHolder |
| `/api/billing/invoices/` | GET, POST | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/invoices/{pk}/` | DELETE, GET, PATCH, PUT | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/invoices/{pk}/apply-advance/` | POST | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/invoices/{pk}/cancel/` | POST | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/invoices/{pk}/refund/` | POST | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/invoices/{pk}/waive/` | POST | billing.InvoiceViewSet | OperandHolder |
| `/api/billing/payments/` | GET, POST | billing.PaymentViewSet | OperandHolder |
| `/api/billing/payments/{pk}/` | DELETE, GET, PATCH, PUT | billing.PaymentViewSet | OperandHolder |
| `/api/billing/price-list/` | GET, POST | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/catalogue/` | GET | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/charge-unbilled/` | POST | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/medicines/` | GET | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/unbilled/` | GET | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/{pk}/` | DELETE, GET, PATCH, PUT | billing.ServicePriceViewSet | OperandHolder |
| `/api/billing/price-list/{pk}/retire/` | POST | billing.ServicePriceViewSet | OperandHolder |
| `/api/bloodbank/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/bloodbank/inventory/` | GET, POST | bloodbank.BloodInventoryViewSet | OperandHolder |
| `/api/bloodbank/inventory/{pk}/` | DELETE, GET, PATCH, PUT | bloodbank.BloodInventoryViewSet | OperandHolder |
| `/api/bloodbank/requests/` | GET, POST | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/requests/pending/` | GET | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/requests/{pk}/` | DELETE, GET, PATCH, PUT | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/requests/{pk}/approve/` | POST | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/requests/{pk}/issue/` | POST | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/requests/{pk}/reject/` | POST | bloodbank.BloodRequestViewSet | OperandHolder |
| `/api/bloodbank/transactions/` | GET, POST | bloodbank.BloodTransactionViewSet | OperandHolder |
| `/api/bloodbank/transactions/adjust/` | POST | bloodbank.BloodTransactionViewSet | OperandHolder |
| `/api/bloodbank/transactions/receive/` | POST | bloodbank.BloodTransactionViewSet | OperandHolder |
| `/api/bloodbank/transactions/stock_summary/` | GET | bloodbank.BloodTransactionViewSet | OperandHolder |
| `/api/bloodbank/transactions/{pk}/` | DELETE, GET, PATCH, PUT | bloodbank.BloodTransactionViewSet | OperandHolder |
| `/api/clinical/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/clinical/allergies/` | GET, POST | clinical.AllergyViewSet | OperandHolder |
| `/api/clinical/allergies/{pk}/` | DELETE, GET, PATCH, PUT | clinical.AllergyViewSet | OperandHolder |
| `/api/clinical/certificates/` | GET, POST | clinical.MedicalCertificateViewSet | OperandHolder |
| `/api/clinical/certificates/{pk}/` | DELETE, GET, PATCH, PUT | clinical.MedicalCertificateViewSet | OperandHolder |
| `/api/clinical/clinical-notes/` | GET, POST | clinical.ClinicalNoteViewSet | OperandHolder |
| `/api/clinical/clinical-notes/{pk}/` | DELETE, GET, PATCH, PUT | clinical.ClinicalNoteViewSet | OperandHolder |
| `/api/clinical/clinical-notes/{pk}/sign/` | POST | clinical.ClinicalNoteViewSet | OperandHolder |
| `/api/clinical/diagnoses/` | GET, POST | clinical.DiagnosisViewSet | OperandHolder |
| `/api/clinical/diagnoses/{pk}/` | DELETE, GET, PATCH, PUT | clinical.DiagnosisViewSet | OperandHolder |
| `/api/clinical/diagnoses/{pk}/sign/` | POST | clinical.DiagnosisViewSet | OperandHolder |
| `/api/clinical/immunizations/` | GET, POST | clinical.ImmunizationViewSet | OperandHolder |
| `/api/clinical/immunizations/{pk}/` | DELETE, GET, PATCH, PUT | clinical.ImmunizationViewSet | OperandHolder |
| `/api/clinical/medical-records/` | GET, POST | clinical.MedicalRecordViewSet | OperandHolder |
| `/api/clinical/medical-records/{pk}/` | DELETE, GET, PATCH, PUT | clinical.MedicalRecordViewSet | OperandHolder |
| `/api/clinical/prescription-items/` | GET, POST | clinical.PrescriptionItemViewSet | OperandHolder |
| `/api/clinical/prescription-items/{pk}/` | DELETE, GET, PATCH, PUT | clinical.PrescriptionItemViewSet | OperandHolder |
| `/api/clinical/prescriptions/` | GET, POST | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/prescriptions/safety-check/` | POST | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/prescriptions/transcribe/` | POST | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/prescriptions/{pk}/` | DELETE, GET, PATCH, PUT | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/prescriptions/{pk}/revisions/` | GET | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/prescriptions/{pk}/verify/` | POST | clinical.PrescriptionViewSet | OperandHolder |
| `/api/clinical/procedures/` | GET, POST | clinical.ProcedureViewSet | OperandHolder |
| `/api/clinical/procedures/{pk}/` | DELETE, GET, PATCH, PUT | clinical.ProcedureViewSet | OperandHolder |
| `/api/clinical/referrals/` | GET, POST | clinical.ReferralViewSet | OperandHolder |
| `/api/clinical/referrals/{pk}/` | DELETE, GET, PATCH, PUT | clinical.ReferralViewSet | OperandHolder |
| `/api/clinical/service-orders/` | GET, POST | clinical.ServiceOrderViewSet | OperandHolder |
| `/api/clinical/service-orders/{pk}/` | DELETE, GET, PATCH, PUT | clinical.ServiceOrderViewSet | OperandHolder |
| `/api/clinical/vitals/` | GET, POST | clinical.VitalSignViewSet | OperandHolder |
| `/api/clinical/vitals/{pk}/` | DELETE, GET, PATCH, PUT | clinical.VitalSignViewSet | OperandHolder |
| `/api/compounder/` | GET, POST | compounder.CompounderViewSet | OperandHolder |
| `/api/compounder/{pk}/` | DELETE, GET, PATCH, PUT | compounder.CompounderViewSet | OperandHolder |
| `/api/consent/forms/` | GET | consent.ConsentFormListView | IsAuthenticated |
| `/api/consent/forms/{id}/` | GET | consent.ConsentFormDetailView | IsAuthenticated |
| `/api/consent/privacy-notice/` | GET | consent.PrivacyNoticeView | IsAuthenticated |
| `/api/consent/records/` | GET, POST | consent.ConsentRecordListView | IsAuthenticated |
| `/api/consent/records/{id}/` | GET | consent.ConsentRecordDetailView | IsAuthenticated |
| `/api/consent/records/{id}/revoke/` | POST | consent.ConsentRecordRevokeView | IsAuthenticated |
| `/api/consent/rights-requests/` | GET, POST | consent.RightsRequestListView | IsAuthenticated |
| `/api/consent/rights-requests/{id}/respond/` | POST | consent.RightsRequestRespondView | IsAuthenticated |
| `/api/consent/shares/` | GET, POST | consent.RecordShareListView | IsAuthenticated |
| `/api/consent/shares/received/` | GET | consent.ReceivedShareListView | IsAuthenticated |
| `/api/consent/shares/{id}/access-log/` | GET | consent.RecordShareAccessLogView | IsAuthenticated |
| `/api/consent/shares/{id}/records/` | GET | consent.SharedRecordsView | IsAuthenticated |
| `/api/consent/shares/{id}/revoke/` | POST | consent.RecordShareRevokeView | IsAuthenticated |
| `/api/docs/` | GET | config.SwaggerUIView | ApiDocsAccess |
| `/api/doctors/` | GET, POST | doctors.DoctorViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/doctors/{pk}/` | DELETE, GET, PATCH, PUT | doctors.DoctorViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/doctors/{pk}/verify-registration/` | POST | doctors.DoctorViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/documents/` | GET | documents.DocumentListView | IsAuthenticated |
| `/api/documents/categories/` | GET | documents.DocumentCategoryListView | IsAuthenticated |
| `/api/documents/categories/{id}/` | GET | documents.DocumentCategoryDetailView | IsAuthenticated |
| `/api/documents/patient/{patient_id}/` | GET | documents.PatientDocumentListView | IsAuthenticated |
| `/api/documents/patient/{patient_id}/upload/` | POST | documents.PatientDocumentUploadView | IsAuthenticated |
| `/api/documents/search/` | GET | documents.DocumentSearchView | IsAuthenticated |
| `/api/documents/{id}/` | GET, DELETE | documents.DocumentDetailView | IsAuthenticated |
| `/api/documents/{id}/download/` | GET | documents.DocumentDownloadView | IsAuthenticated |
| `/api/documents/{id}/preview/` | GET | documents.DocumentPreviewView | IsAuthenticated |
| `/api/emergency/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/emergency/emergency-visits/` | GET, POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/dashboard/` | GET | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/` | DELETE, GET, PATCH, PUT | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/add_medication/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/add_note/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/add_order/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/add_vitals/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/administer_medication/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/admit_to_ipd/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/charge_slip/` | GET | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/complete_triage/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/discharge/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/refer/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/start_consultation/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/emergency-visits/{pk}/start_triage/` | POST | emergency.EmergencyVisitViewSet | OperandHolder |
| `/api/emergency/medications/` | GET, POST | emergency.EmergencyMedicationViewSet | OperandHolder |
| `/api/emergency/medications/{pk}/` | DELETE, GET, PATCH, PUT | emergency.EmergencyMedicationViewSet | OperandHolder |
| `/api/emergency/orders/` | GET, POST | emergency.EmergencyOrderViewSet | OperandHolder |
| `/api/emergency/orders/{pk}/` | DELETE, GET, PATCH, PUT | emergency.EmergencyOrderViewSet | OperandHolder |
| `/api/emergency/orders/{pk}/complete/` | POST | emergency.EmergencyOrderViewSet | OperandHolder |
| `/api/emergency/triage/` | GET, POST | emergency.EmergencyTriageViewSet | OperandHolder |
| `/api/emergency/triage/{pk}/` | DELETE, GET, PATCH, PUT | emergency.EmergencyTriageViewSet | OperandHolder |
| `/api/emergency/vitals/` | GET, POST | emergency.EmergencyVitalsViewSet | OperandHolder |
| `/api/emergency/vitals/{pk}/` | DELETE, GET, PATCH, PUT | emergency.EmergencyVitalsViewSet | OperandHolder |
| `/api/encounters/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/encounters/doctor-schedules/` | GET, POST | encounters.DoctorScheduleViewSet | OperandHolder |
| `/api/encounters/doctor-schedules/{pk}/` | DELETE, GET, PATCH, PUT | encounters.DoctorScheduleViewSet | OperandHolder |
| `/api/encounters/queue-tokens/` | GET, POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/call-next/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/estimates/` | GET | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/issue/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/` | DELETE, GET, PATCH, PUT | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/acknowledge/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/call/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/cancel/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/complete/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/no-show/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/ready/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/requeue/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/skip/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/queue-tokens/{pk}/start-consultation/` | POST | encounters.QueueTokenViewSet | OperandHolder |
| `/api/encounters/visits/` | GET, POST | encounters.VisitViewSet | OperandHolder |
| `/api/encounters/visits/{pk}/` | DELETE, GET, PATCH, PUT | encounters.VisitViewSet | OperandHolder |
| `/api/fhir/Patient/{resource_id}/\everything/?` | GET | fhir.PatientEverythingView | IsAdmin |
| `/api/fhir/metadata` | GET | fhir.CapabilityStatementView | AllowAny |
| `/api/fhir/metadata/` | GET | fhir.CapabilityStatementView | AllowAny |
| `/api/fhir/{resource_type}/?` | GET | fhir.ResourceSearchView | IsAdmin |
| `/api/fhir/{resource_type}/{resource_id}/?` | GET | fhir.ResourceReadView | IsAdmin |
| `/api/home/` | GET | home.home_dashboard | IsAuthenticated |
| `/api/home/stats/` | GET | home.home_stats_summary | IsAuthenticated |
| `/api/home/stats/detail/` | GET | home.home_dashboard | IsAuthenticated |
| `/api/hospital/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/hospital/beds/` | GET, POST | hospital.BedViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/beds/{pk}/` | DELETE, GET, PATCH, PUT | hospital.BedViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/departments/` | GET, POST | hospital.DepartmentViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/departments/{pk}/` | DELETE, GET, PATCH, PUT | hospital.DepartmentViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/directory/` | GET | hospital.HospitalDirectoryView | IsAuthenticated |
| `/api/hospital/hospitals/` | GET, POST | hospital.HospitalViewSet | IsAuthenticated, OperandHolder |
| `/api/hospital/hospitals/{pk}/` | DELETE, GET, PATCH, PUT | hospital.HospitalViewSet | IsAuthenticated, OperandHolder |
| `/api/hospital/role-restrictions/` | GET, POST | hospital.RoleModuleRestrictionViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/role-restrictions/{pk}/` | DELETE, GET, PATCH, PUT | hospital.RoleModuleRestrictionViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/rooms/` | GET, POST | hospital.RoomViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/rooms/{pk}/` | DELETE, GET, PATCH, PUT | hospital.RoomViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/security-overview/` | GET | hospital.security_overview | IsAuthenticated |
| `/api/hospital/wards/` | GET, POST | hospital.WardViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/wards/with-beds/` | POST | hospital.WardViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/hospital/wards/{pk}/` | DELETE, GET, PATCH, PUT | hospital.WardViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/ipd/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/ipd/admissions/` | GET, POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/awaiting_final_bill/` | GET | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/` | DELETE, GET, PATCH, PUT | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/allocate_bed/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/complete_discharge/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/final_bill/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/initiate_discharge/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/readiness/` | GET | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/release_bed/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/admissions/{pk}/transfer/` | POST | ipd.AdmissionViewSet | OperandHolder |
| `/api/ipd/bed-allocations/` | GET, POST | ipd.BedAllocationViewSet | OperandHolder |
| `/api/ipd/bed-allocations/available_beds/` | GET | ipd.BedAllocationViewSet | OperandHolder |
| `/api/ipd/bed-allocations/{pk}/` | DELETE, GET, PATCH, PUT | ipd.BedAllocationViewSet | OperandHolder |
| `/api/ipd/discharge-notes/` | GET, POST | ipd.DischargeNoteViewSet | OperandHolder |
| `/api/ipd/discharge-notes/{pk}/` | DELETE, GET, PATCH, PUT | ipd.DischargeNoteViewSet | OperandHolder |
| `/api/ipd/discharge-plans/` | GET, POST | ipd.DischargePlanViewSet | OperandHolder |
| `/api/ipd/discharge-plans/{pk}/` | DELETE, GET, PATCH, PUT | ipd.DischargePlanViewSet | OperandHolder |
| `/api/ipd/discharge-summaries/` | GET, POST | ipd.DischargeSummaryViewSet | OperandHolder |
| `/api/ipd/discharge-summaries/{pk}/` | DELETE, GET, PATCH, PUT | ipd.DischargeSummaryViewSet | OperandHolder |
| `/api/ipd/discharge-summaries/{pk}/finalize/` | POST | ipd.DischargeSummaryViewSet | OperandHolder |
| `/api/laboratory/` | GET, POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/by_sample/` | GET | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/critical-results/` | GET | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/imaging/` | GET, POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/cancel/` | POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/images/` | GET, POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/images/{doc_id}/` | GET | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/perform/` | POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/report/` | POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/imaging/{pk}/schedule/` | POST | laboratory.ImagingStudyViewSet | OperandHolder |
| `/api/laboratory/lab-results/` | GET, POST | laboratory.LabResultViewSet | OperandHolder |
| `/api/laboratory/lab-results/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.LabResultViewSet | OperandHolder |
| `/api/laboratory/reference-ranges/` | GET, POST | laboratory.LabReferenceRangeViewSet | OperandHolder |
| `/api/laboratory/reference-ranges/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.LabReferenceRangeViewSet | OperandHolder |
| `/api/laboratory/result-verifications/` | GET, POST | laboratory.ResultVerificationViewSet | IsLabStaff |
| `/api/laboratory/result-verifications/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.ResultVerificationViewSet | IsLabStaff |
| `/api/laboratory/sample-collections/` | GET, POST | laboratory.SampleCollectionViewSet | OperandHolder |
| `/api/laboratory/sample-collections/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.SampleCollectionViewSet | OperandHolder |
| `/api/laboratory/sample-dispatches/` | GET, POST | laboratory.SampleDispatchViewSet | IsLabStaff |
| `/api/laboratory/sample-dispatches/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.SampleDispatchViewSet | IsLabStaff |
| `/api/laboratory/verification-policy/` | GET, POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/` | DELETE, GET, PATCH, PUT | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/acknowledge_critical/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/cancel/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/collect_sample/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/dispatch_sample/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/enter_result/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/receive_sample/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/reject_result/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/release_result/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/start_processing/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/laboratory/{pk}/verify_result/` | POST | laboratory.LabTestViewSet | OperandHolder |
| `/api/notifications/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/notifications/consents/` | GET, POST | notifications.ConsentViewSet | OperandHolder |
| `/api/notifications/consents/check/` | GET | notifications.ConsentViewSet | OperandHolder |
| `/api/notifications/consents/grant/` | POST | notifications.ConsentViewSet | OperandHolder |
| `/api/notifications/consents/revoke/` | POST | notifications.ConsentViewSet | OperandHolder |
| `/api/notifications/consents/{pk}/` | DELETE, GET, PATCH, PUT | notifications.ConsentViewSet | OperandHolder |
| `/api/notifications/deliveries/` | GET | notifications.NotificationDeliveryViewSet | OperandHolder |
| `/api/notifications/deliveries/{pk}/` | GET | notifications.NotificationDeliveryViewSet | OperandHolder |
| `/api/notifications/notifications/` | GET, POST | notifications.NotificationViewSet | OperandHolder |
| `/api/notifications/notifications/{pk}/` | DELETE, GET, PATCH, PUT | notifications.NotificationViewSet | OperandHolder |
| `/api/notifications/notifications/{pk}/mark_read/` | POST | notifications.NotificationViewSet | OperandHolder |
| `/api/notifications/otp-verifications/` | GET | notifications.OTPVerificationViewSet | IsPlatformAdmin |
| `/api/notifications/otp-verifications/{pk}/` | GET | notifications.OTPVerificationViewSet | IsPlatformAdmin |
| `/api/notifications/twilio/status/` | POST | notifications.TwilioStatusView | AllowAny |
| `/api/notifications/voice-calls/` | GET | notifications.VoiceCallFallbackViewSet | OperandHolder |
| `/api/notifications/voice-calls/{pk}/` | GET | notifications.VoiceCallFallbackViewSet | OperandHolder |
| `/api/nurses/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/nurses/assessments/` | GET, POST | nurses.NursingAssessmentViewSet | OperandHolder |
| `/api/nurses/assessments/{pk}/` | DELETE, GET, PATCH, PUT | nurses.NursingAssessmentViewSet | OperandHolder |
| `/api/nurses/care-tasks/` | GET, POST | nurses.CareTaskViewSet | OperandHolder |
| `/api/nurses/care-tasks/my_tasks/` | GET | nurses.CareTaskViewSet | OperandHolder |
| `/api/nurses/care-tasks/{pk}/` | DELETE, GET, PATCH, PUT | nurses.CareTaskViewSet | OperandHolder |
| `/api/nurses/care-tasks/{pk}/complete/` | POST | nurses.CareTaskViewSet | OperandHolder |
| `/api/nurses/care-tasks/{pk}/start/` | POST | nurses.CareTaskViewSet | OperandHolder |
| `/api/nurses/mar-administrations/` | GET, POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/` | DELETE, GET, PATCH, PUT | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/administer/` | POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/exclude/` | POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/hold/` | POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/mark_missed/` | POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar-administrations/{pk}/refuse/` | POST | nurses.MARAdministrationViewSet | OperandHolder |
| `/api/nurses/mar/` | GET, POST | nurses.MARViewSet | OperandHolder |
| `/api/nurses/mar/due_medications/` | GET | nurses.MARViewSet | OperandHolder |
| `/api/nurses/mar/schedule-preview/` | POST | nurses.MARViewSet | OperandHolder |
| `/api/nurses/mar/{pk}/` | DELETE, GET, PATCH, PUT | nurses.MARViewSet | OperandHolder |
| `/api/nurses/mar/{pk}/generate_schedule/` | POST | nurses.MARViewSet | OperandHolder |
| `/api/nurses/mar/{pk}/prn/` | POST | nurses.MARViewSet | OperandHolder |
| `/api/nurses/medication-rounds/` | GET, POST | nurses.MedicationRoundViewSet | OperandHolder |
| `/api/nurses/medication-rounds/{pk}/` | DELETE, GET, PATCH, PUT | nurses.MedicationRoundViewSet | OperandHolder |
| `/api/nurses/notes/` | GET, POST | nurses.NursingNoteViewSet | OperandHolder |
| `/api/nurses/notes/{pk}/` | DELETE, GET, PATCH, PUT | nurses.NursingNoteViewSet | OperandHolder |
| `/api/nurses/nurses/` | GET, POST | nurses.NurseViewSet | OperandHolder |
| `/api/nurses/nurses/{pk}/` | DELETE, GET, PATCH, PUT | nurses.NurseViewSet | OperandHolder |
| `/api/nurses/patient-assignments/` | GET, POST | nurses.PatientAssignmentViewSet | OperandHolder |
| `/api/nurses/patient-assignments/assign_patients/` | POST | nurses.PatientAssignmentViewSet | OperandHolder |
| `/api/nurses/patient-assignments/{pk}/` | DELETE, GET, PATCH, PUT | nurses.PatientAssignmentViewSet | OperandHolder |
| `/api/nurses/ward-assignments/` | GET, POST | nurses.NurseWardAssignmentViewSet | OperandHolder |
| `/api/nurses/ward-assignments/{pk}/` | DELETE, GET, PATCH, PUT | nurses.NurseWardAssignmentViewSet | OperandHolder |
| `/api/patient-hospitals/` | GET, POST | patients.PatientHospitalViewSet | OperandHolder |
| `/api/patient-hospitals/{pk}/` | DELETE, GET, PATCH, PUT | patients.PatientHospitalViewSet | OperandHolder |
| `/api/patients/` | GET, POST | patients.PatientViewSet | OperandHolder |
| `/api/patients/documents/{doc_id}/` | DELETE | patients.PatientViewSet | OperandHolder |
| `/api/patients/link/` | POST | patients.PatientViewSet | OperandHolder |
| `/api/patients/lookup/` | GET | patients.PatientViewSet | OperandHolder |
| `/api/patients/{pk}/` | DELETE, GET, PATCH, PUT | patients.PatientViewSet | OperandHolder |
| `/api/patients/{pk}/allergy-status/` | POST | patients.PatientViewSet | OperandHolder |
| `/api/patients/{pk}/documents/` | GET, POST | patients.PatientViewSet | OperandHolder |
| `/api/patients/{pk}/timeline/` | GET | patients.PatientViewSet | OperandHolder |
| `/api/pharmacy-sales/` | GET, POST | pharmacy.SaleViewSet | OperandHolder |
| `/api/pharmacy-sales/dispense-prescription/` | POST | pharmacy.SaleViewSet | OperandHolder |
| `/api/pharmacy-sales/h1-register/` | GET | pharmacy.SaleViewSet | OperandHolder |
| `/api/pharmacy-sales/{pk}/` | DELETE, GET, PATCH, PUT | pharmacy.SaleViewSet | OperandHolder |
| `/api/pharmacy-sales/{pk}/return/` | POST | pharmacy.SaleViewSet | OperandHolder |
| `/api/pharmacy/` | GET, POST | pharmacy.MedicineViewSet | OperandHolder |
| `/api/pharmacy/formulary/` | GET | pharmacy.MedicineViewSet | OperandHolder |
| `/api/pharmacy/{pk}/` | DELETE, GET, PATCH, PUT | pharmacy.MedicineViewSet | OperandHolder |
| `/api/procurement/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/procurement/consignment-settlements/` | GET, POST | procurement.ConsignmentSettlementViewSet | OperandHolder |
| `/api/procurement/consignment-settlements/{pk}/` | DELETE, GET, PATCH, PUT | procurement.ConsignmentSettlementViewSet | OperandHolder |
| `/api/procurement/grn-items/` | GET, POST | procurement.GoodsReceiptItemViewSet | ReadOnlyScopePermission |
| `/api/procurement/grn-items/{pk}/` | DELETE, GET, PATCH, PUT | procurement.GoodsReceiptItemViewSet | ReadOnlyScopePermission |
| `/api/procurement/grns/` | GET, POST | procurement.GoodsReceiptViewSet | ReadOnlyScopePermission |
| `/api/procurement/grns/{pk}/` | DELETE, GET, PATCH, PUT | procurement.GoodsReceiptViewSet | ReadOnlyScopePermission |
| `/api/procurement/purchase-items/` | GET, POST | procurement.PurchaseItemViewSet | RequiresHospitalScope |
| `/api/procurement/purchase-items/{pk}/` | DELETE, GET, PATCH, PUT | procurement.PurchaseItemViewSet | RequiresHospitalScope |
| `/api/procurement/purchases/` | GET, POST | procurement.PurchaseOrderViewSet | RequiresHospitalScope |
| `/api/procurement/purchases/{pk}/` | DELETE, GET, PATCH, PUT | procurement.PurchaseOrderViewSet | RequiresHospitalScope |
| `/api/procurement/purchases/{pk}/cancel/` | POST | procurement.PurchaseOrderViewSet | RequiresHospitalScope |
| `/api/procurement/purchases/{pk}/receive/` | POST | procurement.PurchaseOrderViewSet | RequiresHospitalScope |
| `/api/procurement/quotations/` | GET, POST | procurement.QuotationViewSet | OperandHolder |
| `/api/procurement/quotations/{pk}/` | DELETE, GET, PATCH, PUT | procurement.QuotationViewSet | OperandHolder |
| `/api/procurement/quotations/{pk}/accept/` | POST | procurement.QuotationViewSet | OperandHolder |
| `/api/procurement/requisitions/` | GET, POST | procurement.RequisitionViewSet | OperandHolder |
| `/api/procurement/requisitions/{pk}/` | DELETE, GET, PATCH, PUT | procurement.RequisitionViewSet | OperandHolder |
| `/api/procurement/requisitions/{pk}/approve/` | POST | procurement.RequisitionViewSet | OperandHolder |
| `/api/procurement/requisitions/{pk}/order/` | POST | procurement.RequisitionViewSet | OperandHolder |
| `/api/procurement/requisitions/{pk}/reject/` | POST | procurement.RequisitionViewSet | OperandHolder |
| `/api/procurement/stock-issues/` | GET, POST | procurement.StockIssueViewSet | OperandHolder |
| `/api/procurement/stock-issues/{pk}/` | DELETE, GET, PATCH, PUT | procurement.StockIssueViewSet | OperandHolder |
| `/api/procurement/stock-transactions/` | GET, POST | procurement.StockTransactionViewSet | ReadOnlyScopePermission |
| `/api/procurement/stock-transactions/adjust/` | POST | procurement.StockTransactionViewSet | ReadOnlyScopePermission |
| `/api/procurement/stock-transactions/{pk}/` | DELETE, GET, PATCH, PUT | procurement.StockTransactionViewSet | ReadOnlyScopePermission |
| `/api/procurement/supplier-returns/` | GET, POST | procurement.SupplierReturnViewSet | OperandHolder |
| `/api/procurement/supplier-returns/{pk}/` | DELETE, GET, PATCH, PUT | procurement.SupplierReturnViewSet | OperandHolder |
| `/api/procurement/suppliers/` | GET, POST | procurement.SupplierViewSet | RequiresHospitalScope |
| `/api/procurement/suppliers/{pk}/` | DELETE, GET, PATCH, PUT | procurement.SupplierViewSet | RequiresHospitalScope |
| `/api/redoc/` | GET | config.RedocView | ApiDocsAccess |
| `/api/reports/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/reports/analytics/ai-scribe/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/appointments/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/billing/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/bloodbank/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/clinical/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/dashboard/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/doctors/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/emergency/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/financial/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/appointments/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/beds/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/emergency/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/laboratory/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/medicine/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/patients/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/queue/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/forecast/revenue/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/inventory/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/ipd/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/laboratory/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/operational/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/patient-summary/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/patients/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/pharmacy/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/analytics/queue/` | GET | reports.AnalyticsViewSet | IsAuthenticated |
| `/api/reports/saved/` | GET, POST | reports.SavedReportViewSet | IsAuthenticated, IsStaffUser |
| `/api/reports/saved/{pk}/` | DELETE, GET, PATCH, PUT | reports.SavedReportViewSet | IsAuthenticated, IsStaffUser |
| `/api/reports/scheduled/` | GET, POST | reports.ScheduledReportViewSet | IsAuthenticated, IsStaffUser |
| `/api/reports/scheduled/{pk}/` | DELETE, GET, PATCH, PUT | reports.ScheduledReportViewSet | IsAuthenticated, IsStaffUser |
| `/api/reports/snapshots/` | GET | reports.KPISnapshotViewSet | IsAuthenticated |
| `/api/reports/snapshots/{pk}/` | GET | reports.KPISnapshotViewSet | IsAuthenticated |
| `/api/reports/templates/` | GET, POST | reports.ReportTemplateViewSet | IsAuthenticated, IsTemplateEditor |
| `/api/reports/templates/{pk}/` | DELETE, GET, PATCH, PUT | reports.ReportTemplateViewSet | IsAuthenticated, IsTemplateEditor |
| `/api/schema/` | GET | config.SchemaAPIView | ApiDocsAccess |
| `/api/services/` | GET | rest_framework.APIRootView | IsAuthenticated |
| `/api/services/ambulance-trips/` | GET, POST | hospital_services.AmbulanceTripViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulance-trips/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.AmbulanceTripViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulance-trips/{pk}/cancel/` | POST | hospital_services.AmbulanceTripViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulance-trips/{pk}/complete/` | POST | hospital_services.AmbulanceTripViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulance-trips/{pk}/dispatch_trip/` | POST | hospital_services.AmbulanceTripViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulances/` | GET, POST | hospital_services.AmbulanceViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ambulances/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.AmbulanceViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/feedback/` | GET, POST | hospital_services.PatientFeedbackViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/feedback/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.PatientFeedbackViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/feedback/{pk}/respond/` | POST | hospital_services.PatientFeedbackViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/laundry/` | GET, POST | hospital_services.LaundryBatchViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/laundry/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.LaundryBatchViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/laundry/{pk}/returned/` | POST | hospital_services.LaundryBatchViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/leave/` | GET, POST | hospital_services.LeaveRequestViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/leave/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.LeaveRequestViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/leave/{pk}/approve/` | POST | hospital_services.LeaveRequestViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/leave/{pk}/reject/` | POST | hospital_services.LeaveRequestViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/mortuary/` | GET, POST | hospital_services.MortuaryRecordViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/mortuary/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.MortuaryRecordViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/mortuary/{pk}/release/` | POST | hospital_services.MortuaryRecordViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ot-bookings/` | GET, POST | hospital_services.OTBookingViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ot-bookings/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.OTBookingViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ot-bookings/{pk}/cancel/` | POST | hospital_services.OTBookingViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ot-bookings/{pk}/complete/` | POST | hospital_services.OTBookingViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/ot-bookings/{pk}/start/` | POST | hospital_services.OTBookingViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterile-sets/` | GET, POST | hospital_services.SterileSetViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterile-sets/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.SterileSetViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterilization-cycles/` | GET, POST | hospital_services.SterilizationCycleViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterilization-cycles/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.SterilizationCycleViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterilization-cycles/{pk}/issue/` | POST | hospital_services.SterilizationCycleViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/sterilization-cycles/{pk}/return/` | POST | hospital_services.SterilizationCycleViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/templates/` | GET, POST | hospital_services.TextTemplateViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/templates/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.TextTemplateViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/theatres/` | GET, POST | hospital_services.OperatingTheatreViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/services/theatres/{pk}/` | DELETE, GET, PATCH, PUT | hospital_services.OperatingTheatreViewSet | IsAuthenticated, IsStaffUser, IsHospitalMember |
| `/api/terminology/icd10/` | GET | terminology.ICD10SearchView | IsAuthenticated, IsStaffUser |
| `/api/users/` | GET | users.StaffListView | IsAuthenticated |
| `/api/users/invite/` | POST | users.StaffInviteView | IsAuthenticated |
| `/api/users/{user_id}/invite/` | POST | users.StaffInviteResendView | IsAuthenticated |
| `/api/users/{user_id}/membership/` | PATCH | users.StaffMembershipView | IsAuthenticated |
| `/health/` | GET | config.HealthCheckView | — |
| `/health/live/` | GET | config.HealthCheckView | — |
| `/health/ready/` | GET | config.HealthCheckView | — |

480 routes.
