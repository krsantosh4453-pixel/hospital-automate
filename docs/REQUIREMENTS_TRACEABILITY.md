# Requirements Traceability Matrix

Status as of 2026-10-25 (A12, B13, D15 updated 2026-11-03), branch `audit/production-readiness-2026-10-24` (commit after `fd3ff71`).

## Status on 2026-12-02

**Last verified:** 2026-12-02 against `0f33039`. The rows below were last edited on 2026-11-05 and were **not** re-assessed one by one in this audit. What was checked:

- **Totals corrected.** The Totals table (recounted 2026-11-03) no longer matched the rows. Counted from the rows on 2026-12-02: 116 rows — VERIFIED 64, IMPLEMENTED 28, PARTIAL 11, DONE 9, BLOCKED 3, N/A 1, MISSING 0. "DONE (2026-11-05)" was never defined: it marks rows built on 2026-11-05 (D2, D6, F5, F8, H4, I2, I4, I6, J5) and should be read as **IMPLEMENTED** (built and tested by automated tests, not yet exercised end to end) until someone re-verifies them.
- **Deferred integrations.** K5 (Hindi/Hinglish speech), the provider side of K1, K2 and K6 (AI scribe transcription, extraction and discharge assist; K3/K4 are provider-independent safeguards), K7 (SMS/WhatsApp delivery) and K8 (voice calls) depend on Twilio, Whisper/STT or an LLM. The owner has put these **ON HOLD** (2026-11-25). Treat any "VERIFIED (software only)" label on them as: tested with mocks, never with a real provider.
- **Mobile.** This matrix records the web app and backend only. On 2026-12-02 the Flutter app covers the same staff modules and patient portal (see `KNOWN_LIMITATIONS.md` "Web and mobile differences"); mobile is verified by 783 widget/unit tests and a reported 8-role device walk, not row by row against this matrix.
- **Work after 2026-11-05 not reflected in rows:** lab reference ranges and critical values (G-rows, H-14), PRN limits (E-rows, H-10), billing price-list screens and unbilled sweep, lab result rejection, radiology role and image upload, patient self-registration with hospital choice and UHID, OPD nurse triage (C4 now has nurse vitals for queued patients, still no separate "nurse-seen" state — NOT VERIFIED), catalogue lookups when ordering. Evidence: `PRODUCTION_READINESS_MASTER_PLAN.md`, `reports/REMAINING_WORK_COMPLETION_2026-11-25.md`.

**Sources**

- **UI** = `HMS_UI_Structure.md` (section number).
- **P1–P4** = `Hospital_Management_FINAL_MultiHospital_AI.pdf` Parts 1–4.
- **AI** = PDF "AI-First Clinical Consultation".
- **CALL** = PDF "AI Intelligent Call System".
- **MH** = PDF "Multi-Hospital Patient Entry System".

Both documents were read in full. The PDF is 43 pages and contains no images (verified: every page reports 0 embedded images), so the extracted text covers it completely.

**Status values**

| Status | Meaning |
|---|---|
| `VERIFIED` | Short for COMPLETE_AND_VERIFIED. Backend and UI exist, and behaviour is proven by an automated test, a live browser check against a seeded test backend, or both. |
| `IMPLEMENTED` | Short for IMPLEMENTED_NOT_FULLY_VERIFIED. Code exists and is wired up, but the full workflow was not exercised end to end. |
| `PARTIAL` | Some of the requirement exists. |
| `PLACEHOLDER` | Screen or code exists, but it shows or stores nothing real. |
| `MISSING` | Not implemented. |
| `BROKEN` | Implemented but known not to work. |
| `BLOCKED` | Needs external credentials, approvals or infrastructure. |
| `N/A` | Not applicable, with the justification given in the row. |

**Evidence codes**

- **T:file**: an automated test in `backend/security_tests/` or an app `tests.py`.
- **B**: a live browser check against the production build and a seeded test backend (2026-10-25).
- **R**: code review only.

## A. Platform and access management

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| A1 | Super/System admin: hospital list, add, edit | UI 3.1 | VERIFIED | `hospital/views.py` HospitalViewSet (create/delete = platform superuser; edit = that hospital's Admin/Manager); `pages/admin/Hospitals.jsx` | T:test_rbac_and_writes (OrganisationStructure), B |
| A2 | Hospital configuration (code, type, contact) | UI 3.1 | VERIFIED | Hospital.code / hospital_type | T, B |
| A3 | Multi-hospital tenancy and data isolation | MH 4, MH 6, P2 13 | VERIFIED | `users/viewsets.py` HospitalScopedViewSet (fails closed), X-Hospital-ID header | T:test_tenant_isolation (67 models × list/detail), test_rbac_and_writes |
| A4 | Staff login (username/password, hospital-aware) | UI 1.1 | VERIFIED | `users/views.py` staff_login, lockout | T:test_auth, B |
| A5 | Staff SMS OTP (second factor) | UI 1.1 | IMPLEMENTED | Twilio Verify; signed challenge binds OTP to password | T:test_auth (Twilio mocked). Real SMS: BLOCKED (no Twilio credentials) |
| A6 | Forgot password / OTP reset | UI 1.1 | IMPLEMENTED | password/reset, password/reset/confirm | T:test_auth (mocked SMS). Real SMS: BLOCKED |
| A7 | Patient OTP login (name + mobile → OTP) | MH 1, UI 1.2 | IMPLEMENTED | `users/patient_auth.py` | R, existing tests. Real SMS: BLOCKED. Gap: only patients who already have a login can use it, and family members sharing one phone are rejected (see KNOWN_LIMITATIONS) |
| A8 | Patient selects hospital after login | MH 2 | VERIFIED | Hospital directory + PatientLayout auto-select / picker | B |
| A9 | Hospital switcher for staff | UI 1.1, 2 | VERIFIED | Navbar → selectedHospital → X-Hospital-ID | B, T (header tests) |
| A10 | User management | UI 3.1 | VERIFIED | `/api/users/` + `pages/admin/Users.jsx` | T:test_staff_admin, B |
| A11 | Roles and permissions matrix | UI 3.1 | VERIFIED (2026-11-05) | Server-side role classes per membership. A hospital Admin can narrow a non-admin role per module to view only or no access (`hospital.RoleModuleRestriction`), enforced for every hospital-scoped API (`users/module_access.py`); it never widens a role and Admin cannot be restricted; the screens follow it | `hospital/test_role_restrictions.py`, `roleRestrictions.test.jsx`, query-budget test |
| A12 | Delegated / proxy access rules | UI 3.1, P1 10 | VERIFIED | `users/proxy_access.py`: grant-scoped, view-only tokens re-checked on every request (`config/auth_cookies.py`); writes refused; separate proxy identities (2026-11-03) | T:test_proxy_access, E2E `family-access.spec.js` |
| A13 | Departments / clinics setup | UI 3.2 | VERIFIED | Department API (code, head) + page | T, B |
| A14 | Security settings screen | UI 3.1 | VERIFIED | Admin → Security settings (`/admin/security`): effective OTP, dev sign-in, token lifetimes, cookie/HTTPS/HSTS, password rules and rate limits, each marked recommended or not for production. Read only by design (environment variables); no secrets returned | users.test_security_settings (4); browser 2026-10-28 |
| A15 | Audit log viewer (admin only) | UI 3.1, 6 | VERIFIED | Admin → Audit log (`/admin/audit`): filters by action, record type, user and dates; newest first; read only | T:test_rbac_and_writes (AuditTrail), audit.tests.AuditLogFilterTests (5); browser 2026-10-28 |
| A16 | Role-specific dashboards and navigation | UI 2, 3 | IMPLEMENTED | Sidebar uses `canView`; ProtectedRoute checks backend roles | B (Admin role only) |
| A17 | Hindi / English toggle | UI 2, P1 | VERIFIED | Page text translated through the shared UI components (page headers, buttons, form labels/hints/placeholders, tabs, empty states, card/dialog titles, alerts, stat tiles, status badges, table headers, options with explicit values) and directly in page code, including dropdown options (each keeps its English value) and list-driven labels, using `src/assets/i18n/hiPages.js` (~1,900 strings), with `{placeholders}` for sentences with names or numbers and status values matched in any spelling. Patient data stays as entered; option values never change | hindiPages.test.jsx (6); Hindi probe over 30 routes 2026-11-03 (229 → 63 distinct English strings, mostly data) |
| A18 | Breadcrumb bar | UI 2 | IMPLEMENTED (re-checked 2026-11-05) | One bar in the staff shell (Home > section > page) from `config/navigation.js` (`components/Breadcrumbs.jsx`, commit 32ae6b0); PageHeader keeps its own trail only on pages outside the menu | Existing page tests; seen in Playwright runs |
| A19 | Patient context strip (sticky) | UI 2 | IMPLEMENTED (2026-11-05) | Sticky strip on Consultation (`PatientContextStrip.jsx`): UHID at this hospital (added 2026-11-05), age, sex, phone, ward/bed, allergies (a failed check says so) | `patients/test_uhid.py` (UHID of this hospital only) |
| A20 | Global patient search (UHID / name / mobile) | UI 2, 6 | VERIFIED | `/api/patients/?search=` matches name, phone and the acting hospital's UHIDs (never another hospital's) | patients.tests (2 UHID tests); browser 2026-10-28 |
| A21 | Notifications bell / notification center | UI 2, 6 | VERIFIED | Header bell (`HeaderMenus.jsx` NotificationsMenu) lists the hospital's notifications and marks them read | T:test_notifications; browser 2026-10-28 |

## B. Patient registration and portal

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| B1 | Register patient and retrieve persisted record | P1 4.1 | VERIFIED | PatientViewSet | T:test_e2e_workflows |
| B2 | UHID per hospital | MH 5, P1 4 | IMPLEMENTED | PatientHospital.uhid | R |
| B3 | Full demographics (DOB, marital status, ID type, address parts, payer) | P1 4.1 | VERIFIED | Patients form → More details: DOB, marital status, address line / city / district / state / PIN, ID type with only the last 4 characters (full government ID numbers are not stored), payer type / name / policy | patients.tests (3 demographic tests); browser 2026-10-28 |
| B4 | Emergency contact / relative | P1 4.1 | VERIFIED | `patients.tests` (4 emergency-contact tests); browser check 2026-10-28 | Added 2026-10-28: name, relation, phone on the patient; a name needs a phone |
| B5 | Duplicate prevention / existing-patient match | — | VERIFIED | Staff registration with a mobile number already registered at that hospital returns 409 with the matches; staff open the existing record or confirm a different person (`confirm_new`). Other hospitals' patients are never shown | patients.tests (3 duplicate tests); browser 2026-10-28 |
| B6 | Patient portal home | MH 3, UI 4 | VERIFIED | `pages/patient/*` | B |
| B7 | Book appointment (specialty → doctor → slot) | UI 4 | IMPLEMENTED | Patient appointment page | B (render only) |
| B8 | My appointments / queue token status | UI 4 | IMPLEMENTED | PatientQueue (15 s polling) | B (render only) |
| B9 | Medical records (longitudinal EHR, read-only) | UI 4, P1 9 | VERIFIED | `GET /api/patients/{id}/timeline/`: visits, diagnoses, notes, vitals, prescriptions, lab, imaging, admissions, ER, nursing notes, vaccinations, certificates and referrals, newest first; every read audited. Patient portal → My health record shows the patient's own record at all their hospitals (released results and signed reports only, no doctor/nursing notes) | patients.test_timeline (4); browser 2026-10-28 |
| B10 | Prescriptions / lab reports (released only) | UI 4 | VERIFIED | Patients see only Released lab results | T:test_e2e_workflows |
| B11 | Documents upload / view by folder | P4 11, UI 4 | VERIFIED | Hospital-scoped, content-checked, audited downloads | T:test_documents |
| B12 | Consent and record sharing (recipient, scope, expiry, revoke, audit) | UI 4, P1 10 | VERIFIED | `consent/` app + PatientConsent page | T:test_consent_sharing, B (signing) |
| B13 | Proxy / caregiver management | UI 4 | VERIFIED | Patient adds/removes up to 5 family members (`users/proxy_views.py`, `components/patient/FamilyAccessCard.jsx`); Family tab on the patient login (`components/auth/ProxyLoginPanel.jsx`) (2026-11-03) | T:test_proxy_access, E2E `family-access.spec.js` |
| B14 | Language / communication preferences | UI 4 | PARTIAL | Language: yes. Channel opt-in/out: API only (`consents/grant`, `revoke`) | T:test_notifications |
| B15 | Notification history (SMS / WhatsApp / voice log) | UI 4 | PARTIAL | `/api/notifications/deliveries/` (staff); no patient page | T:test_notifications |

## C. Appointments, reception and OPD

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| C1 | Appointment booking, calendar, status | P1 3 | VERIFIED | AppointmentViewSet | T:test_e2e_workflows, appointments tests |
| C2 | Cancel / reschedule | P1 3 | IMPLEMENTED | Actions exist | Existing tests |
| C3 | Appointment → visit → queue token | P1 4.4, CALL 1 | VERIFIED | `queue-tokens/issue/` (previously always 500) | T:test_e2e_workflows, test_notifications |
| C4 | Visit dashboard (new / nurse-seen / doctor-seen / completed) | P1 4.5, UI 3.3 | PARTIAL | Queue statuses; no nurse-seen state | R |
| C5 | Token call, call-next, skip, complete | CALL 3 | IMPLEMENTED | encounters actions | Existing tests |
| C6 | Waiting-time estimate | P1 3.3, CALL 3 | IMPLEMENTED | QueuePredictionService (rule-based, not ML) | R |
| C7 | Emergency quick entry | UI 3.3 | IMPLEMENTED | EmergencyVisit | Existing tests |
| C8 | OPD billing | UI 3.3 | VERIFIED | See H | T |

## D. Doctor consultation and EMR

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| D1 | Vitals (BP, temperature, pulse, RR, SpO2, height, weight, sugar) | P1 5.2, P4 1 | VERIFIED | VitalSign | T:test_e2e_workflows |
| D2 | Extra vitals (BMI, urine output, AVPU, trauma, mobility, O2, intake/output), recorder | P4 1 | DONE (2026-11-05) | VitalSign: pain, GCS, AVPU, urine output (2026-10-28) plus fluid intake, oxygen device and flow (a flow needs a device), mobility, injuries (free text, no trauma score invented) and the recorder (server-set); BMI computed by the API | `clinical/test_vitals_immunizations.py`, Playwright `clinical-assist` |
| D3 | Allergies | P1 5 | IMPLEMENTED | Allergy (now hospital-scoped) | T (isolation) |
| D4 | Current medication / complaint / history and examination | P1 5 | VERIFIED | Clinical notes have structured sections: chief complaint, history of present illness, past history, current medications, examination, assessment, plan, plus free-text other notes (older notes keep working); at least one part required; sections shown in Consultation and the patient timeline | clinical.test_structured_notes (4); browser 2026-11-02 |
| D5 | Diagnosis with ICD-10, type, responsible clinician | P1 6 | VERIFIED | Diagnosis.icd10_code, recorded_by | T:test_e2e_workflows |
| D6 | ICD-10 search by name / code | P1 6 | DONE (2026-11-05) | `terminology` app: ICD-10 table, `load_icd10`, staff search `/api/terminology/icd10/?q=`; diagnosis typeahead in Consultation; ~190 common codes bundled | `terminology/tests.py`, `Icd10Typeahead.test.jsx`, Playwright `clinical-assist` |
| D7 | Investigation / procedure orders | P1 5, P4 2 | IMPLEMENTED | ServiceOrder, Procedure, LabTest | T (lab flow) |
| D8 | Prescription medicine | P1 5 | VERIFIED | Prescription + items; UI saves only on server success | T:test_e2e_workflows |
| D9 | Advice | P1 5 | PARTIAL | Prescription item instructions only | R |
| D10 | Medical certificate | UI 3.4 | VERIFIED | `clinical.test_certificates_referrals` (10); `PrintSheet.test.jsx`; browser check 2026-10-28 | Added 2026-10-28: Consultation → Certificates & referrals. Signed by the requesting doctor's profile; never edited or deleted; patients read their own |
| D11 | Refer to doctor | UI 3.4 | VERIFIED | `clinical.test_certificates_referrals` (6); browser check 2026-10-28 | Added 2026-10-28: to a doctor of the same hospital or an outside facility; only the status changes later; printable letter |
| D12 | Previous visits / timeline | UI 3.4 | VERIFIED | Consultation → History tab and Patients → Medical record (Doctor/Nurse/Admin, care scope applies; the ER "Patient medical record" action opens it) | patients.test_timeline; browser 2026-10-28 |
| D13 | Discharge summary authoring and finalization | P3, P4 7 | VERIFIED | Finalize action (linked doctor), locked after; discharge requires it | T:test_e2e_workflows |
| D14 | Corrections and history of clinical records | Brief 7 | IMPLEMENTED | Audit stores old → new values on every update | T (audit) |
| D15 | Vaccination | P1 5 | VERIFIED | `clinical.Immunization`, `/api/clinical/immunizations/`; recorded from `Consultation.jsx` | T:clinical/test_vitals_immunizations |

## E. Nursing and inpatient

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| E1 | Nursing station list (admitted patients) | P3 35 | VERIFIED | Nurses page lists IPD admissions | B |
| E2 | Admission, ward / room / bed allocation | P3 | VERIFIED | allocate_bed (row-locked) | T:test_e2e_workflows |
| E3 | Nursing notes, shift assessments | P3 36 | VERIFIED | API + Nurses page (saves to server) | T:test_e2e_workflows, B |
| E4 | Nursing vitals (on admitted patients) | P3 36 | IMPLEMENTED | Saved as Focused nursing assessment with vitals | R (UI wired; not browser-saved) |
| E5 | MAR states: due, next due, delay, administered, not given, excluded, PRN | P4 5 | VERIFIED | Scheduled / Administered / Held / Refused / Missed / Vomited / Excluded, is_delayed, PRN | T:test_mar_safety, E2E nurse-mar.spec.js (dose given via UI). No screen creates MAR orders yet: see KNOWN_LIMITATIONS |
| E6 | Bed transfer / doctor transfer | P3 | IMPLEMENTED | admissions transfer action | Existing tests |
| E7 | Discharge planning checklist | P3 34, P4 7 | VERIFIED | Four-item checklist on DischargePlan, ticked from IPD → Discharges; `complete_discharge` refuses until every item, the signed summary and the paid final bill are done (`readiness` lists what is left). Ward nurses keep the patient in care during discharge | ipd.test_discharge_readiness (11), ipd.tests, test_e2e_workflows; browser 2026-10-28 |
| E8 | Discharge notes | P4 7 | IMPLEMENTED | DischargeNote | R |
| E9 | Sample collection / dispatch from ward | P4 3 | VERIFIED | Nurse can collect and dispatch | T:test_e2e_workflows |
| E10 | Drug / consumable order | P4 4 | PARTIAL | Via prescriptions only | R |
| E11 | Blood request / receive / return | P4 6 | IMPLEMENTED | bloodbank requests / transactions | Existing tests |
| E12 | Final billing at discharge | P3 | VERIFIED | Billing → Discharge bills: one live final invoice per stay (`Invoice.admission`), bed days × daily rate plus extra lines; discharge waits for it to be paid | ipd.test_discharge_readiness; browser 2026-10-28 |

## F. Pharmacy and medication safety

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| F1 | Prescription queue → dispensing | P2 4 | VERIFIED | Sale linked to prescription; stock deducted atomically. The RX lookup asks the server (before 2026-11-03 it searched a list the pharmacy page never loaded) | T:test_e2e_workflows, E2E pharmacy.spec.js |
| F2 | Stock deduction with ledger | P2 7 | VERIFIED | StockTransaction OUT / IN / ADJUST | T:test_financial_integrity |
| F3 | Batch and expiry tracking; expired batches blocked | P2 4 | VERIFIED | Expired sale refused | T |
| F4 | OPD sale | P2 4 | VERIFIED | Server-side price | T |
| F5 | OPD / IPD returns | P2 4 | DONE (2026-11-05) | `pharmacy/dispensing.record_return`: return against a sale (sale row locked, never more than sold), restocked only when the pharmacist confirms it is fit and the batch is unexpired (stock ledger entry), else recorded as discarded; refund amount recorded; pharmacist/manager/admin only; audited. Pharmacy page "Medicine returns" card | `pharmacy/test_returns_substitutes.py`, PostgreSQL race test, `saleReturns.test.jsx`, Playwright `pharmacy` |
| F6 | Barcode scan | P2 4 | VERIFIED | Laboratory → Print sample label (Code 39 barcode of the sample number, patient, test, tube) and Scan sample: a USB/handheld scanner's code (or typed number) finds the order at this hospital and offers its next step. The lab worklist now loads for Lab Staff (patient list optional) | laboratory.test_sample_scan (4), code39.test.js (4); browser 2026-10-28. Not tried with a physical scanner |
| F7 | Drug interaction / contraindication alerts | P2 4 | PARTIAL | Phase A (2026-11-03): allergy (incl. drug classes), duplicate salt and a starter list of 8 interactions at prescribing; high alerts need a recorded, audited reason (`clinical/medication_safety.py`). Starter list pending P&T approval; no licensed drug database, no dose checks. | T:clinical/test_medication_safety, E2E `medication-safety.spec.js` |
| F8 | Generic / substitute | P2 4 | DONE (2026-11-05) | Same-salt brand only (salt from the prescribed brand's catalogue entry; refused if unknown or different), pharmacist only, reason required, recorded on the sale and audited. Partial dispensing (`partial: true`) issues part now and the rest later, never more than prescribed, prescription row locked | `pharmacy/test_returns_substitutes.py`, PostgreSQL race test, `dispenseBatches.test.js`, Playwright `pharmacy` |

## G. Laboratory and radiology

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| G1 | Orders, collection, lab number, dispatch, receive, process | P4 3 | VERIFIED | LabTest actions; lab number generated | T:test_e2e_workflows, B (page) |
| G2 | Result entry, verification, release (lab staff only) | UI 3.7 | VERIFIED | Role-restricted actions; status not editable directly | T, E2E laboratory.spec.js |
| G3 | Result printing / export | UI 3.7 | IMPLEMENTED | `PrintSheet.test.jsx` (released-only, abnormal flags) | Added 2026-10-28: print / Save-as-PDF on the Laboratory page and patient Lab reports, released results only. Not clicked through in a browser |
| G4 | Radiology | P1 | VERIFIED | Radiology page (`/radiology`) and `/api/laboratory/imaging/`: doctor orders (modality, region, clinical question, priority), technician (Lab Staff) schedules and performs, a doctor reports and signs (findings + impression, then locked); radiologists see studies awaiting report outside their own care, never via another hospital's role; patients see only signed reports in Lab reports; printable report | laboratory.test_imaging (8); browser 2026-10-28 |
| G5 | Collection queue view (patient, UHID, lab no., ward, count) | P4 3 | PARTIAL | Lab page list; no ward / UHID columns | B |

## H. Billing, payments and insurance

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| H1 | Invoice line items, quantity, subtotal, discount, tax, total (server computed, Decimal) | P2 16, P4 8 | VERIFIED | `billing/services.py` | T:test_financial_integrity |
| H2 | Payments, receipts, outstanding balance | P2 6 | VERIFIED | record_payment (row lock, idempotency) | T |
| H3 | Refunds | P2 6 | VERIFIED | refund action | T |
| H4 | Advance payments | P2 6 | DONE (2026-11-05) | `billing/advances.py`: per-patient advance account and append-only ledger (deposit, applied to bill, returned from bill, refunded); account and invoice rows locked, idempotency keys, balance never below zero; adjusting records an ordinary "Advance" payment on the invoice; plain payment/refund APIs refuse the "Advance" method; every movement audited. Billing page "Advance payments" card | `billing/test_advances.py` (9), `test_concurrency` (2 PostgreSQL race tests), `advancePayments.test.jsx`, Playwright `advance-payment` |
| H5 | Duplicate-payment prevention | Brief 4 | VERIFIED | Idempotency-Key | T |
| H6 | Insurance / TPA claims | UI 3.8 | IMPLEMENTED | InsuranceClaim (amount ≤ invoice) | Existing tests |
| H7 | Invoice PDF / export | P2 16 | IMPLEMENTED | Layout shared with the tested PrintSheet | Added 2026-10-28: patient Bills page prints the invoice with payments (browser "Save as PDF"); staff Billing already had Print Bill. Not clicked through in a browser |
| H8 | IPD / discharge billing | UI 3.8 | VERIFIED | Same as E12: started days are counted on the server; billing roles see only patient name, dates and days, not the admission record | ipd.test_discharge_readiness; browser 2026-10-28 |

## I. Inventory and supply chain

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| I1 | Suppliers, purchase orders, GRN, stock ledger | P2 5 | IMPLEMENTED | procurement app | procurement tests (36) |
| I2 | Purchase requisition → approval | P2 5 | DONE (2026-11-05) | `procurement/workflows.py`: raised by store/pharmacy/nursing; approved or rejected (with reason) by an admin or manager other than the requester; ordered directly or by accepting a quotation; row-locked; audited. Inventory > Requisitions tab | `procurement/test_workflows.py`, `requisitionsPanel.test.jsx`, Playwright `procurement` |
| I3 | Opening stock / stock adjustment | P2 5 | VERIFIED | Ledger entries on create and correction | T |
| I4 | Supplier return, department issue, consignment, quotation | P2 5 | DONE (2026-11-05) | Quotations per approved requisition (accepting one orders at its prices, rejects the rest; expired refused). Issue to a department (never below zero, never an expired batch, idempotency key). Return to supplier against a receipt line, never more than received, with credit amount. Consignment orders settled for what was used. Every stock change in the ledger. PO cancellation from the screen (admin/manager, only before goods arrive, reason, audited); PO status now changes only through receive/cancel. Receipts lock the order (two invoices at once can no longer over-receive) | `procurement/test_workflows.py` (13), 2 PostgreSQL race tests, Playwright `procurement` |
| I5 | Expiry monitoring | P2 5 | IMPLEMENTED | Pharmacy alerts, KPIs | B (page renders) |
| I6 | CSSD / laundry | P2 5, UI 3.9 | DONE (2026-11-05) | `hospital_services`: instrument sets and sterilization cycles (only sterile, unexpired sets with a passed indicator are issued; one live cycle per set; issue and return); laundry batches sent per department and received back (never more than sent, shortfall shown) | `hospital_services/tests.py`, `resourcePanel.test.jsx` |

## J. Emergency and other services

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| J1 | ER patient list, triage, vitals, orders, medication | P4 12–13 | IMPLEMENTED | emergency app actions | Existing tests (4) |
| J2 | ER → inpatient transfer, ER discharge | P4 13 | IMPLEMENTED | admit_to_ipd, discharge | R |
| J3 | ER action menu (all 24 actions) | P4 13 | VERIFIED | Emergency → All actions on every ER row: all 24 spec actions. ER-owned ones run in place (doctor notes, allergy, investigation results, consent / emergency / generic forms, drug receive, transfer to IP, charge slip + bill preview, ER discharge summary, medical certificate); vitals, service order, drug request and discharge reuse the ER dialogs; sample collection/dispatch, blood request/receive, bed transfer, billing, update details and medical record open that module with the patient chosen (`?patient=&q=`). The ER board no longer fails for doctors (nurse list optional) | emergency.test_er_actions (5), erActions.test.js (24-action spec check); browser 2026-10-28 |
| J4 | Blood bank | UI 3.12 | IMPLEMENTED | Inventory, requests, transactions | Existing tests |
| J5 | Ambulance, mortuary, phlebotomy, OT / procedure room | UI 3.12, P1 | DONE (2026-11-05) | OT: theatres and bookings, no overlapping bookings (theatre row locked), start, complete, cancel with reason. Ambulance: fleet and calls, one trip per ambulance (locked), dispatch, complete, cancel. Mortuary: receive, release only by a doctor/manager with the receiver's name, relation and ID last 4 (not written to the audit log) and, for police cases, the clearance reference. Phlebotomy is the existing sample collection in Laboratory (sample ID, barcode, collector) | `hospital_services/tests.py`, 2 PostgreSQL race tests, Playwright `hospital-services` |
| J6 | HR, feedback, custom templates | UI 3.2 | PARTIAL (2026-11-05) | Staff leave (apply, overlap refused, decided by an admin or manager other than the applicant), patient feedback recorded by staff and answered or closed by a manager, text templates (doctors write, nurses read, per hospital). Not built: payroll, attendance, shift roster beyond nurse ward duty, feedback from the patient portal, inserting templates into notes | `hospital_services/tests.py`, Playwright `hospital-services` |
| J7 | MIS dashboard and reports | UI 3.1 | VERIFIED | Reports page on server KPIs | T (dashboard API), B |

## K. AI, notifications and ML

| ID | Requirement | Source | Status | Implementation | Evidence |
|---|---|---|---|---|---|
| K1 | Recording with consent → STT → transcript | AI 1 | VERIFIED (software) | ai_scribe; consent required | T:test_ai_scribe_safety (mock provider). Real STT: BLOCKED (no provider key) |
| K2 | Structured extraction (symptoms, complaint, history, medicines, allergies, duration, summary), schema-validated | AI 2 | VERIFIED (software) | `_validate_extraction` coerces to schema | T |
| K3 | "AI Draft — Pending Review" until approval; no auto-finalize | AI 7, UI 5 | VERIFIED | review_label; read-only status; linked doctor approves | T, B (label shown) |
| K4 | Provider failure does not corrupt records | Brief 14 | VERIFIED | 503 response; no note is written | T |
| K5 | Hindi / Hinglish speech | AI 2 | BLOCKED | Depends on the chosen STT provider; not validated | — |
| K6 | Discharge-summary AI assist, patient-friendly explanation | UI 5 | PARTIAL (2026-11-05) | Doctor-only draft from the admission's records (`/api/ai/discharge/`), required review checkbox, outcome audited; no patient-friendly version; real AI provider untested | `ai_advanced/tests.py`, `DischargeDraftAssist.test.jsx`, Playwright `clinical-assist` |
| K7 | Waiting-list notifications with consent and delivery log | CALL 1, 7 | PARTIAL (2026-11-05) | In-app sent and logged; patients choose SMS/WhatsApp/voice/email contact in the portal (consent rows the engine honours); admin dashboard shows each delivery attempt with its result; Celery retries; voice fallback. Real SMS/WhatsApp/email sending needs provider credentials | `notifications/test_patient_preferences.py`, `notificationPreferences.test.jsx`, Playwright `family-access`. Real channels: BLOCKED (credentials) |
| K8 | Voice-call fallback, acknowledgement, "no answer ≠ left" | CALL 3 | PARTIAL (2026-11-05) | Call queued after SMS/WhatsApp finally fail, once per patient and event, skipped if the patient was reached; 3 attempts; admin log. Provider `noop` by default; no real call tested; no answer/acknowledgement tracking | `notifications/test_voice_fallback.py` |
| K9 | ML / DL use cases | P2 12 | N/A | Not implemented on purpose: no labelled data, validation or monitoring available, and the PDF itself says "only after validation". Queue estimates are rule-based. | — |
| K10 | ABDM / ABHA | P1 3.5 | BLOCKED | Mounted at `/api/abdm/` behind `ABDM_ENABLED` (off in production); needs ABDM sandbox credentials and approval | — |
| K11 | FHIR / HL7 interoperability | P1 2 | BLOCKED | FHIR R4 read API mounted at `/api/fhir/` behind `FHIR_ENABLED` (off in production, Admin only); needs a conformance and security review | — |

## Totals

**Recounted 2026-12-02** from the rows above (each row once):

| Status | Count | Share |
|---|---|---|
| VERIFIED (some are "software only": real provider not tested) | 64 | 55.2% |
| IMPLEMENTED | 28 | 24.1% |
| DONE (2026-11-05; read as IMPLEMENTED, see "Status on 2026-12-02") | 9 | 7.8% |
| PARTIAL | 11 | 9.5% |
| PLACEHOLDER | 0 | 0% |
| MISSING | 0 | 0% |
| BROKEN | 0 known | 0% |
| BLOCKED | 3 | 2.6% |
| N/A | 1 | 0.9% |
| **Total** | **116** | |

The 2026-11-03 count (VERIFIED 64, IMPLEMENTED 26, PARTIAL 8, MISSING 14, BLOCKED 3, N/A 1) is superseded; rows changed on 2026-11-05 without the table being recounted.

The production-readiness report derives its completion percentages from these counts.
