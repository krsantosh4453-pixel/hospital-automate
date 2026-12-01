# Mobile app vs web app: feature gap report

Date: 2026-11-25 · Branch: `ui/redesign-2026-10-25`

Goal: the mobile app (`hospital-automate-mobile/`) should do everything the
web app (`src/`) does, with the same structure and look. Nothing that already
exists in the mobile app is removed; only missing pieces are added.

## How this was measured

1. **Pages.** Every route in `src/App.jsx` (42 pages) was matched against the
   mobile router (`lib/core/routing/app_router.dart`) and sidebar
   (`lib/features/navigation/nav_config.dart`). In the mobile app, a sidebar
   page that has not been built opens a placeholder ("not in this app
   version").
2. **Features.** Every button on the web that does something calls a backend
   endpoint. The script listed all endpoints the web calls (**304**) and all
   the mobile app calls (**120**). **191 endpoints are used only by the web**.
   They are listed per module in the appendix.

**Limits.** The endpoint diff is a strong signal, but it is not exact. A few
mobile paths are built at run time (for example lab steps), so some lines in
the appendix may already work in the app. Each module is checked by hand
before it is built. Layout and visual details (tabs, filters, tables) are
compared page by page during the build, not in this report.

## Summary

| Status | Pages |
|---|---|
| Built in mobile, close to web | Patient portal (except Consent), Doctor home/queue/consultation/prescriptions, Lab worklist, Billing desk, Nurse ward, Pharmacy dispensing, Emergency, IPD, AI scribe (basic) |
| Built in mobile but **view-only or partial** | Admin → Hospitals, Departments, Users; Patients and Appointments for roles other than Doctor/Receptionist; Queue (no call/skip/no-show actions) |
| **Missing in mobile** (opens the placeholder) | Admin dashboard, Roles, Permissions, Nurse duty, Audit log, Security, Hospital setup, Emergency access, Doctors, Compounder, Radiology, Blood bank, Inventory, Services, Reports, Patient consent, Hospital selection, Staff invite |

## Module by module

Legend: ✅ same as web · 🟡 partly there · ❌ missing

### 1. Administration (Admin, Hospital Manager)

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/admin` Admin dashboard | ❌ | Stat tiles (active staff, invite pending, departments, doctors), Administration areas grid, Recent activity (audit), Delivery log, Voice call log, Data rights requests |
| `/admin/users` Users | 🟡 list only | Invite staff (form + invite link), change role, change department, remove/restore access, new invite link, search + role/status filters, totals |
| `/admin/roles` Roles | ❌ | Role descriptions page |
| `/admin/permissions` Permissions | ❌ | Module access per role (role restrictions) |
| `/admin/departments` Departments | 🟡 list only | Add/edit department, head of department |
| `/admin/hospitals` Hospitals | 🟡 overview only | Edit hospital details, rooms, wards with beds, directory |
| `/admin/nurse-duty` Nurse duty | ❌ | Ward assignments, assign patients to nurses |
| `/admin/audit` Audit log | ❌ | Audit log list + detail, filters |
| `/admin/security` Security | ❌ | Security settings, security overview |
| `/admin/setup` Hospital setup | ❌ | New hospital, wards, beds, staff wizard |
| `/emergency-access` Emergency access | ❌ | Break-glass start / end / review |

### 2. Front desk and OPD

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/patients` Patients | 🟡 | Patient documents, full edit for other roles |
| `/appointments` Appointments | 🟡 | All-roles view, reschedule/cancel flows |
| `/queue` Queue | 🟡 | Call, call next, ready, start consultation, skip, no-show, requeue, complete, acknowledge, wait estimates |
| `/doctors` Doctors | ❌ | Doctor directory and availability |

### 3. Doctor and clinical

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/consultation` | 🟡 | Certificates, immunizations, referrals, service orders |
| `/prescription` | 🟡 | Verify prescription, transcribe |
| `/ai-scribe` | 🟡 | Start/stop recording, upload audio, transcribe, draft generate/regenerate/review/approve/reject, discharge summary draft |

### 4. Nursing and compounder

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/nurses` | 🟡 nurse role only | My tasks, MAR: administer / hold / refuse / mark missed, generate schedule, assign patients |
| `/compounter` | ❌ | Compounder workspace |

### 5. Laboratory and radiology

| Web page | Mobile | Missing in mobile (verify, see Limits) |
|---|---|---|
| `/laboratory` | 🟡 | By-sample lookup, reference ranges, critical result acknowledge, result verification/rejection screens |
| `/radiology` | ❌ | Imaging orders: schedule, perform, report, images, cancel |

### 6. Pharmacy, inventory and procurement

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/pharmacy` | 🟡 | Formulary, sale returns, H1 register |
| `/inventory` | ❌ | Suppliers, requisitions (approve/reject/order), quotations, purchases (receive/cancel), GRNs, stock issues, adjustments, supplier returns, consignment settlements |

### 7. Billing

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/billing` | 🟡 | Advances (deposit, refund, apply to invoice), price list (add/retire, catalogue), unbilled charges |

### 8. IPD, emergency, blood bank, services, reports

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/ipd` | 🟡 | Allocate/release bed, discharge readiness, initiate/complete discharge, discharge notes |
| `/emergency` | 🟡 | Triage start/complete, vitals, notes, orders, medications, start consultation, refer, admit to IPD, discharge, charge slip, dashboard |
| `/blood-bank` | ❌ | Inventory, requests (approve/reject/issue), transactions |
| `/services` | ❌ | OT bookings, theatres, ambulances and trips, laundry, mortuary, CSSD (sterile sets, cycles), leave, feedback, templates |
| `/reports` | ❌ | Analytics dashboard |

### 9. Patient portal

| Web page | Mobile | Missing in mobile |
|---|---|---|
| `/patient/consent` | ❌ | Consent forms, privacy notice, consent records + revoke, data rights requests, record shares (create/revoke/access log), received shares, family access (add/revoke), notification consents |
| `/patient/appointments` | 🟡 | Self-cancel, self-reschedule |
| `/patient/documents` | 🟡 | Download |

## Build order (proposed)

Each phase is finished, tested (`flutter test`, analyze) and checked on the
emulator before the next one starts. Existing mobile screens stay; missing
parts are added next to them, matching the web layout.

1. **Administration**: admin dashboard, users (invite/role/department/access), roles, permissions, departments, hospitals, nurse duty, audit log, security, setup, emergency access
2. **Front desk and OPD**: queue actions, appointments, patients, doctors directory
3. **Clinical**: consultation extras, prescription verify, AI scribe full flow
4. **Nursing and compounder**
5. **Laboratory and radiology**
6. **Pharmacy, inventory and procurement**
7. **Billing extras**
8. **IPD, emergency, blood bank, services, reports**
9. **Patient portal**: consent and sharing, self-service appointments, downloads

## Appendix: endpoints the web calls and the mobile app does not

Grouped by module, with the web files that call them.
`:id` is a record id; `:query` is a query-string helper.


### ai (12)

- `ai/consultation-sessions/:id/start_recording/  <-`
- `ai/consultation-sessions/:id/stop_recording/  <-`
- `ai/consultation-sessions/:id/transcribe/  <-`
- `ai/consultation-sessions/:id/upload_audio/  <-`
- `ai/discharge/admissions/:id/draft-review/  <-`
- `ai/discharge/admissions/:id/draft/  <-`
- `ai/drafts/:id/approve/  <-`
- `ai/drafts/:id/generate/  <-`
- `ai/drafts/:id/regenerate/  <-`
- `ai/drafts/:id/reject/  <-`
- `ai/drafts/:id/review/  <-`
- `ai/reviews/:id/  <-`

### appointments (2)

- `appointments/:id/self-cancel/  <-`
- `appointments/:id/self-reschedule/  <-`

### audit (5)

- `audit/audit-logs/  <-`
- `audit/audit-logs/:id/  <-`
- `audit/break-glass/  <-`
- `audit/break-glass/:id/end/  <-`
- `audit/break-glass/:id/review/  <-`

### auth (5)

- `auth/csrf/  <-`
- `auth/patient/family-access/  <-`
- `auth/patient/family-access/:id/revoke/  <-`
- `auth/security-settings/  <-`
- `auth/staff/invite/:id/  <-`

### billing (9)

- `billing/advances/  <-`
- `billing/advances/:id/refund/  <-`
- `billing/advances/deposit/  <-`
- `billing/invoices/:id/apply-advance/  <-`
- `billing/price-list/  <-`
- `billing/price-list/:id/retire/  <-`
- `billing/price-list/catalogue/  <-`
- `billing/price-list/charge-unbilled/  <-`
- `billing/price-list/unbilled/  <-`

### bloodbank (9)

- `bloodbank/inventory/  <-`
- `bloodbank/inventory/:id/  <-`
- `bloodbank/requests/  <-`
- `bloodbank/requests/:id/  <-`
- `bloodbank/requests/:id/approve/  <-`
- `bloodbank/requests/:id/issue/  <-`
- `bloodbank/requests/:id/reject/  <-`
- `bloodbank/transactions/  <-`
- `bloodbank/transactions/:id/  <-`

### clinical (10)

- `clinical/certificates/  <-`
- `clinical/certificates/:id/  <-`
- `clinical/immunizations/  <-`
- `clinical/immunizations/:id/  <-`
- `clinical/prescriptions/:id/verify/  <-`
- `clinical/prescriptions/transcribe/  <-`
- `clinical/referrals/  <-`
- `clinical/referrals/:id/  <-`
- `clinical/service-orders/  <-`
- `clinical/service-orders/:id/  <-`

### compounder (2)

- `compounder/  <-`
- `compounder/:id/  <-`

### consent (13)

- `consent/forms/  <-`
- `consent/privacy-notice/  <-`
- `consent/records/  <-`
- `consent/records/:query/  <-`
- `consent/records/:id/revoke/  <-`
- `consent/rights-requests/  <-`
- `consent/rights-requests/:query/  <-`
- `consent/rights-requests/:id/respond/  <-`
- `consent/shares/  <-`
- `consent/shares/:id/access-log/  <-`
- `consent/shares/:id/records/  <-`
- `consent/shares/:id/revoke/  <-`
- `consent/shares/received/  <-`

### documents (1)

- `documents/:id/download/  <-`

### emergency (16)

- `emergency/emergency-visits/:id/add_medication/  <-`
- `emergency/emergency-visits/:id/add_note/  <-`
- `emergency/emergency-visits/:id/add_order/  <-`
- `emergency/emergency-visits/:id/add_vitals/  <-`
- `emergency/emergency-visits/:id/administer_medication/  <-`
- `emergency/emergency-visits/:id/admit_to_ipd/  <-`
- `emergency/emergency-visits/:id/charge_slip/  <-`
- `emergency/emergency-visits/:id/complete_triage/  <-`
- `emergency/emergency-visits/:id/discharge/  <-`
- `emergency/emergency-visits/:id/refer/  <-`
- `emergency/emergency-visits/:id/start_consultation/  <-`
- `emergency/emergency-visits/:id/start_triage/  <-`
- `emergency/emergency-visits/dashboard/:id/  <-`
- `emergency/medications/:id/  <-`
- `emergency/orders/:id/  <-`
- `emergency/vitals/:id/  <-`

### encounters (10)

- `encounters/queue-tokens/:id/acknowledge/  <-`
- `encounters/queue-tokens/:id/call/  <-`
- `encounters/queue-tokens/:id/complete/  <-`
- `encounters/queue-tokens/:id/no-show/  <-`
- `encounters/queue-tokens/:id/ready/  <-`
- `encounters/queue-tokens/:id/requeue/  <-`
- `encounters/queue-tokens/:id/skip/  <-`
- `encounters/queue-tokens/:id/start-consultation/  <-`
- `encounters/queue-tokens/call-next/:id/  <-`
- `encounters/queue-tokens/estimates/:id/  <-`

### home (1)

- `home/stats/:id/  <-`

### hospital (6)

- `hospital/directory/:query/  <-`
- `hospital/role-restrictions/:query/  <-`
- `hospital/role-restrictions/:id/:query/  <-`
- `hospital/rooms/  <-`
- `hospital/security-overview/  <-`
- `hospital/wards/with-beds/  <-`

### ipd (8)

- `ipd/admissions/:id/allocate_bed/  <-`
- `ipd/admissions/:id/complete_discharge/  <-`
- `ipd/admissions/:id/initiate_discharge/  <-`
- `ipd/admissions/:id/readiness/  <-`
- `ipd/admissions/:id/release_bed/  <-`
- `ipd/bed-allocations/:id/  <-`
- `ipd/discharge-notes/  <-`
- `ipd/discharge-notes/:id/  <-`

### laboratory (25)

- `laboratory/:id/acknowledge_critical/  <-`
- `laboratory/:id/cancel/  <-`
- `laboratory/:id/collect_sample/  <-`
- `laboratory/:id/dispatch_sample/  <-`
- `laboratory/:id/enter_result/  <-`
- `laboratory/:id/receive_sample/  <-`
- `laboratory/:id/reject_result/  <-`
- `laboratory/:id/release_result/  <-`
- `laboratory/:id/start_processing/  <-`
- `laboratory/:id/verify_result/  <-`
- `laboratory/by_sample/  <-`
- `laboratory/critical-results/:id/  <-`
- `laboratory/imaging/  <-`
- `laboratory/imaging/:query/  <-`
- `laboratory/imaging/:id/cancel/  <-`
- `laboratory/imaging/:id/images/  <-`
- `laboratory/imaging/:id/images/:id/  <-`
- `laboratory/imaging/:id/perform/  <-`
- `laboratory/imaging/:id/report/  <-`
- `laboratory/imaging/:id/schedule/  <-`
- `laboratory/lab-results/:id/  <-`
- `laboratory/reference-ranges/  <-`
- `laboratory/result-verifications/:id/  <-`
- `laboratory/sample-collections/:id/  <-`
- `laboratory/sample-dispatches/:id/  <-`

### notifications (7)

- `notifications/consents/  <-`
- `notifications/consents/:id/  <-`
- `notifications/consents/check/  <-`
- `notifications/consents/grant/  <-`
- `notifications/consents/revoke/  <-`
- `notifications/deliveries/:id/  <-`
- `notifications/voice-calls/:id/  <-`

### nurses (7)

- `nurses/care-tasks/my_tasks/  <-`
- `nurses/mar-administrations/:id/administer/  <-`
- `nurses/mar-administrations/:id/hold/  <-`
- `nurses/mar-administrations/:id/mark_missed/  <-`
- `nurses/mar-administrations/:id/refuse/  <-`
- `nurses/mar/:id/generate_schedule/  <-`
- `nurses/patient-assignments/assign_patients/  <-`

### patients (2)

- `patients/:id/documents/  <-`
- `patients/documents/:id/  <-`

### pharmacy (1)

- `pharmacy/formulary/  <-`

### pharmacy-sales (2)

- `pharmacy-sales/:id/return/  <-`
- `pharmacy-sales/h1-register/  <-`

### procurement (22)

- `procurement/consignment-settlements/:query/  <-`
- `procurement/grn-items/:id/  <-`
- `procurement/grns/:id/  <-`
- `procurement/purchase-items/:id/  <-`
- `procurement/purchases/  <-`
- `procurement/purchases/:id/  <-`
- `procurement/purchases/:id/:query/  <-`
- `procurement/purchases/:id/cancel/:query/  <-`
- `procurement/purchases/:id/receive/:query/  <-`
- `procurement/quotations/  <-`
- `procurement/quotations/:query/  <-`
- `procurement/quotations/:id/accept/:query/  <-`
- `procurement/requisitions/:query/  <-`
- `procurement/requisitions/:id/approve/:query/  <-`
- `procurement/requisitions/:id/order/:query/  <-`
- `procurement/requisitions/:id/reject/:query/  <-`
- `procurement/stock-issues/:query/  <-`
- `procurement/stock-transactions/adjust/  <-`
- `procurement/supplier-returns/:query/  <-`
- `procurement/suppliers/  <-`
- `procurement/suppliers/:id/  <-`
- `procurement/suppliers/:id/:query/  <-`

### reports (1)

- `reports/analytics/dashboard/  <-`

### services (11)

- `services/ambulance-trips/  <-`
- `services/ambulances/  <-`
- `services/feedback/  <-`
- `services/laundry/  <-`
- `services/leave/  <-`
- `services/mortuary/  <-`
- `services/ot-bookings/  <-`
- `services/sterile-sets/  <-`
- `services/sterilization-cycles/  <-`
- `services/templates/  <-`
- `services/theatres/  <-`

### users (4)

- `users/:query/  <-`
- `users/:id/invite/  <-`
- `users/:id/membership/  <-`
- `users/invite/  <-`
