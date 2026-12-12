"""
Progressive sign-in lockout and the Admin unlock (2026-12-02).

The first five wrong passwords behave as before. From then on each new lock
waits longer: 1, 2, 4, 8, then at most 15 minutes. Nothing locks an account
for good. Idea from Keycloak's DefaultBruteForceProtector (Apache-2.0),
re-implemented here. All data is synthetic.
"""

from unittest import mock

from django.contrib.auth import get_user_model
from django.core.cache import cache
from django.test import SimpleTestCase, TestCase, override_settings
from rest_framework.test import APIClient

from audit.models import AuditLog
from hospital.models import Hospital
from patients.models import Patient
from security_tests.test_tenant_isolation import make_staff
from users import security
from users.models import StaffRole

User = get_user_model()
PASSWORD = "synthetic-Pass-123"
WRONG = "wrong-Pass-999"
STAFF_URL = "/api/auth/staff/login/"


class Clock:
    """A controllable clock for users.security._now."""

    def __init__(self, start=1_800_000_000.0):
        self.now = start

    def __call__(self):
        return self.now

    def advance(self, seconds):
        self.now += seconds


class LockoutScheduleTests(SimpleTestCase):
    def test_first_four_failures_never_wait(self):
        for failures in range(0, 5):
            self.assertEqual(security.lockout_wait_seconds(failures), 0 if failures < 5 else 60)

    def test_waits_grow_one_two_four_eight_then_cap_at_fifteen_minutes(self):
        waits = [security.lockout_wait_seconds(n) for n in range(5, 12)]
        self.assertEqual(waits, [60, 120, 240, 480, 900, 900, 900])

    def test_message_names_the_minutes_left_and_keeps_the_known_phrase(self):
        self.assertEqual(
            security.locked_out_message(60),
            "Too many failed sign-in attempts. Try again in 1 minute or reset your password.",
        )
        self.assertIn("Try again in 15 minutes", security.locked_out_message(900))
        self.assertIn("Try again in 2 minutes", security.locked_out_message(61))


@override_settings(RATE_LIMIT_ENABLED=False, STAFF_LOGIN_REQUIRE_OTP=False)
class ProgressiveLockoutTests(TestCase):
    def setUp(self):
        cache.clear()
        self.clock = Clock()
        patcher = mock.patch("users.security._now", self.clock)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.hospital = Hospital.objects.create(name="Synthetic Progressive Hospital", is_active=True)
        self.user, _ = make_staff("lock_synthetic", self.hospital, role=StaffRole.NURSE)
        self.user.email = "lock.synthetic@example.org"
        self.user.save(update_fields=["email"])
        self.client = APIClient()

    def login(self, identifier="lock_synthetic", password=WRONG, url=STAFF_URL):
        return self.client.post(url, {"username": identifier, "password": password}, format="json")

    def fail(self, times, identifier="lock_synthetic"):
        for _ in range(times):
            self.assertEqual(self.login(identifier).status_code, 401)

    def assert_locked_for(self, seconds, identifier="lock_synthetic"):
        response = self.login(identifier, PASSWORD)
        self.assertEqual(response.status_code, 429)
        self.assertEqual(response.json()["error"], security.locked_out_message(seconds))
        self.assertEqual(response["Retry-After"], str(seconds))
        return response

    def test_first_five_failures_are_answered_as_before(self):
        self.fail(5)
        self.assert_locked_for(60)

    def test_each_new_lock_waits_longer_up_to_fifteen_minutes(self):
        self.fail(5)
        for wait in (60, 120, 240, 480, 900, 900):
            self.assert_locked_for(wait)
            self.clock.advance(wait)
            self.fail(1)
        self.assert_locked_for(900)

    def test_a_lock_ends_by_itself_and_the_password_then_works(self):
        self.fail(5)
        self.clock.advance(59)
        self.assert_locked_for(1)
        self.clock.advance(1)
        self.assertEqual(self.login(password=PASSWORD).status_code, 200)
        # A correct password clears the count: five fresh tries again.
        self.fail(4)
        self.assertEqual(self.login(password=PASSWORD).status_code, 200)

    def test_no_permanent_lock_after_many_failures(self):
        self.fail(5)
        for _ in range(20):
            self.clock.advance(900)
            self.fail(1)
        self.clock.advance(900)
        self.assertEqual(self.login(password=PASSWORD).status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.is_active)

    def test_attempts_during_a_lock_do_not_lengthen_it(self):
        self.fail(5)
        for _ in range(10):
            self.assertEqual(self.login().status_code, 429)
        self.clock.advance(60)
        self.fail(1)
        self.assert_locked_for(120)

    def test_failures_are_forgotten_twelve_hours_after_the_last_one(self):
        self.fail(4)
        self.clock.advance(12 * 60 * 60 + 1)
        self.fail(4)
        self.assertEqual(self.login(password=PASSWORD).status_code, 200)

    def test_an_unknown_name_gets_exactly_the_same_replies(self):
        self.fail(5)
        self.fail(5, identifier="nobody_synthetic")
        real = self.login(password=PASSWORD)
        ghost = self.login("nobody_synthetic", PASSWORD)
        self.assertEqual((real.status_code, real.json(), real["Retry-After"]),
                         (ghost.status_code, ghost.json(), ghost["Retry-After"]))
        self.clock.advance(60)
        self.fail(1)
        self.fail(1, identifier="nobody_synthetic")
        self.assertEqual(self.login(password=PASSWORD).json(), self.login("nobody_synthetic", PASSWORD).json())

    def test_username_and_email_share_one_progression(self):
        self.fail(3)
        self.fail(2, identifier="LOCK.SYNTHETIC@example.org")
        self.assert_locked_for(60, identifier="lock.synthetic@example.org")

    def test_the_otp_start_path_counts_and_is_refused_too(self):
        url = "/api/auth/staff/login/otp/start/"
        for _ in range(5):
            self.assertEqual(self.login(url=url).status_code, 401)
        self.assertEqual(self.login(password=PASSWORD, url=url).status_code, 429)
        self.assert_locked_for(60)

    def test_patient_sign_in_cannot_be_used_to_bypass_or_reset_a_staff_lock(self):
        patient_login = "/api/auth/patient/login/"
        for _ in range(5):
            response = self.client.post(patient_login, {"email": "lock.synthetic@example.org", "password": WRONG},
                                        format="json")
            self.assertEqual(response.status_code, 401)
        # The account is locked for staff sign-in as well ...
        self.assert_locked_for(60)
        # ... and the right password on the patient path does not clear it.
        locked = self.client.post(patient_login, {"email": "lock.synthetic@example.org", "password": PASSWORD},
                                  format="json")
        self.assertEqual(locked.status_code, 429)
        self.assert_locked_for(60)

    def test_lockout_start_is_audited_once_per_lock(self):
        self.fail(5)
        for _ in range(3):
            self.login(password=PASSWORD)
        started = AuditLog.objects.filter(action="auth.staff_login.lockout_started")
        self.assertEqual(started.count(), 1)
        self.assertIn('"wait_seconds": 60', started.get().details)
        self.assertEqual(AuditLog.objects.filter(action="auth.staff_login.locked").count(), 3)
        self.clock.advance(60)
        self.fail(1)
        self.assertEqual(started.count(), 2)
        self.assertIn('"wait_seconds": 120', started.order_by("-id").first().details)

    def test_audit_never_stores_the_password(self):
        self.fail(5)
        for log in AuditLog.objects.filter(action__startswith="auth.staff_login"):
            self.assertNotIn(WRONG, log.details)
            self.assertNotIn(PASSWORD, log.details)


@override_settings(RATE_LIMIT_ENABLED=False)
class PatientProgressiveLockoutTests(TestCase):
    def setUp(self):
        cache.clear()
        self.clock = Clock()
        patcher = mock.patch("users.security._now", self.clock)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.user = User.objects.create_user("pat_synthetic", email="pat.synthetic@example.com", password=PASSWORD)
        Patient.objects.create(user=self.user, name="Pat Synthetic", age=40, gender="Female", phone="9811100009",
                               email_verified=True, status="Active")
        self.client = APIClient()

    def email_login(self, password):
        return self.client.post("/api/auth/patient/login/", {"email": "pat.synthetic@example.com",
                                                             "password": password}, format="json")

    def test_patient_waits_grow_the_same_way_and_are_audited(self):
        for _ in range(5):
            self.assertEqual(self.email_login(WRONG).status_code, 401)
        locked = self.email_login(PASSWORD)
        self.assertEqual(locked.status_code, 429)
        self.assertEqual(locked.json()["error"], security.locked_out_message(60))
        self.assertTrue(AuditLog.objects.filter(action="auth.patient_login.lockout_started").exists())
        self.clock.advance(60)
        self.assertEqual(self.email_login(WRONG).status_code, 401)
        self.assertEqual(self.email_login(PASSWORD).json()["error"], security.locked_out_message(120))


@override_settings(RATE_LIMIT_ENABLED=False, STAFF_LOGIN_REQUIRE_OTP=False)
class AdminUnlockTests(TestCase):
    def setUp(self):
        cache.clear()
        self.hospital = Hospital.objects.create(name="Synthetic Unlock Hospital", is_active=True)
        self.other = Hospital.objects.create(name="Synthetic Other Hospital", is_active=True)
        self.admin, _ = make_staff("admin_synthetic", self.hospital, role=StaffRole.ADMIN)
        self.manager, _ = make_staff("manager_synthetic", self.hospital, role=StaffRole.HOSPITAL_MANAGER)
        self.nurse, _ = make_staff("nurse_synthetic", self.hospital, role=StaffRole.NURSE)
        self.nurse.email = "nurse.synthetic@example.org"
        self.nurse.save(update_fields=["email"])
        self.other_admin, _ = make_staff("other_admin_synthetic", self.other, role=StaffRole.ADMIN)
        self.url = f"/api/users/{self.nurse.id}/sign-in-lock/"
        self.anon = APIClient()

    def as_user(self, user, hospital):
        client = APIClient()
        client.force_authenticate(user)
        client.credentials(HTTP_X_HOSPITAL_ID=str(hospital.id))
        return client

    def lock_nurse(self, identifier="nurse_synthetic"):
        for _ in range(5):
            self.anon.post(STAFF_URL, {"username": identifier, "password": WRONG}, format="json")
        locked = self.anon.post(STAFF_URL, {"username": identifier, "password": PASSWORD}, format="json")
        self.assertEqual(locked.status_code, 429)

    def test_admin_sees_the_lock_and_unlocks_it(self):
        self.lock_nurse()
        admin = self.as_user(self.admin, self.hospital)
        status_reply = admin.get(self.url)
        self.assertEqual(status_reply.status_code, 200)
        self.assertTrue(status_reply.json()["locked"])
        self.assertTrue(any(row["id"] == self.nurse.id and row["sign_in_locked"]
                            for row in admin.get("/api/users/").json()["staff"]))

        unlocked = admin.delete(self.url)
        self.assertEqual(unlocked.status_code, 200)
        self.assertEqual(unlocked.json(), {"was_locked": True})
        self.assertEqual(self.anon.post(STAFF_URL, {"username": "nurse_synthetic", "password": PASSWORD},
                                        format="json").status_code, 200)
        log = AuditLog.objects.get(action="auth.staff_login.unlocked")
        self.assertEqual(log.user_id, self.admin.id)
        self.assertEqual(log.hospital_id, self.hospital.id)
        self.assertIn(f'"staff_user_id": {self.nurse.id}', log.details)

    def test_unlock_also_clears_a_lock_made_by_typing_the_email(self):
        self.lock_nurse(identifier="nurse.synthetic@example.org")
        self.as_user(self.admin, self.hospital).delete(self.url)
        self.assertEqual(self.anon.post(STAFF_URL, {"username": "nurse.synthetic@example.org", "password": PASSWORD},
                                        format="json").status_code, 200)

    def test_unlocking_an_account_that_is_not_locked_says_so(self):
        reply = self.as_user(self.admin, self.hospital).delete(self.url)
        self.assertEqual(reply.json(), {"was_locked": False})

    def test_a_hospital_manager_cannot_unlock(self):
        self.lock_nurse()
        reply = self.as_user(self.manager, self.hospital).delete(self.url)
        self.assertEqual(reply.status_code, 403)
        self.assertFalse(AuditLog.objects.filter(action="auth.staff_login.unlocked").exists())
        self.assertEqual(self.anon.post(STAFF_URL, {"username": "nurse_synthetic", "password": PASSWORD},
                                        format="json").status_code, 429)

    def test_other_staff_cannot_unlock_or_read_the_lock(self):
        self.lock_nurse()
        nurse_peer, _ = make_staff("peer_synthetic", self.hospital, role=StaffRole.NURSE)
        client = self.as_user(nurse_peer, self.hospital)
        self.assertEqual(client.delete(self.url).status_code, 403)
        self.assertEqual(client.get(self.url).status_code, 403)

    def test_an_admin_of_another_hospital_cannot_unlock(self):
        self.lock_nurse()
        reply = self.as_user(self.other_admin, self.other).delete(self.url)
        self.assertEqual(reply.status_code, 404)
        # Naming the nurse's hospital does not help: the admin is not a member there.
        reply = self.as_user(self.other_admin, self.hospital).delete(self.url)
        self.assertEqual(reply.status_code, 403)

    def test_signed_out_callers_and_patients_cannot_unlock(self):
        self.assertEqual(self.anon.delete(self.url).status_code, 401)
        patient_user = User.objects.create_user("patient_unlock_synthetic", password=PASSWORD)
        Patient.objects.create(user=patient_user, name="Patient Synthetic", age=30, gender="Male",
                               phone="9811100010", status="Active")
        self.assertEqual(self.as_user(patient_user, self.hospital).delete(self.url).status_code, 403)
