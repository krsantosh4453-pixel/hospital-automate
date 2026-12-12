"""Admin view and end of a staff member's sign-in lock: /api/users/<id>/sign-in-lock/."""

from django.contrib.auth import get_user_model
from django.core.cache import cache
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from audit.models import AuditLog
from hospital.models import Hospital
from patients.models import Patient
from security_tests.test_tenant_isolation import make_staff
from users.models import StaffRole

User = get_user_model()
PASSWORD = "synthetic-Pass-123"
WRONG = "wrong-Pass-999"
STAFF_URL = "/api/auth/staff/login/"


@override_settings(RATE_LIMIT_ENABLED=False, STAFF_LOGIN_REQUIRE_OTP=False)
class StaffSignInLockTests(TestCase):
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

    def sign_in(self, identifier, password=PASSWORD):
        return self.anon.post(STAFF_URL, {"username": identifier, "password": password}, format="json")

    def lock_nurse(self, identifier="nurse_synthetic"):
        for _ in range(5):
            self.sign_in(identifier, WRONG)
        self.assertEqual(self.sign_in(identifier).status_code, 429)

    def test_admin_sees_the_lock_and_unlocks_it(self):
        self.lock_nurse()
        admin = self.as_user(self.admin, self.hospital)
        status_reply = admin.get(self.url)
        self.assertEqual(status_reply.status_code, 200)
        self.assertTrue(status_reply.json()["locked"])

        unlocked = admin.delete(self.url)
        self.assertEqual(unlocked.status_code, 200)
        self.assertEqual(unlocked.json(), {"was_locked": True})
        self.assertFalse(admin.get(self.url).json()["locked"])
        self.assertEqual(self.sign_in("nurse_synthetic").status_code, 200)
        log = AuditLog.objects.get(action="auth.staff_login.unlocked")
        self.assertEqual(log.user_id, self.admin.id)
        self.assertEqual(log.hospital_id, self.hospital.id)
        self.assertIn(f'"staff_user_id": {self.nurse.id}', log.details)

    def test_unlock_also_clears_a_lock_made_by_typing_the_email(self):
        self.lock_nurse(identifier="nurse.synthetic@example.org")
        self.as_user(self.admin, self.hospital).delete(self.url)
        self.assertEqual(self.sign_in("nurse.synthetic@example.org").status_code, 200)

    def test_unlocking_an_account_that_is_not_locked_says_so(self):
        reply = self.as_user(self.admin, self.hospital).delete(self.url)
        self.assertEqual(reply.json(), {"was_locked": False})

    def test_a_hospital_manager_cannot_unlock(self):
        self.lock_nurse()
        reply = self.as_user(self.manager, self.hospital).delete(self.url)
        self.assertEqual(reply.status_code, 403)
        self.assertFalse(AuditLog.objects.filter(action="auth.staff_login.unlocked").exists())
        self.assertEqual(self.sign_in("nurse_synthetic").status_code, 429)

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
        self.assertEqual(self.sign_in("nurse_synthetic").status_code, 429)

    def test_signed_out_callers_and_patients_cannot_unlock(self):
        self.assertEqual(self.anon.delete(self.url).status_code, 401)
        patient_user = User.objects.create_user("patient_unlock_synthetic", password=PASSWORD)
        Patient.objects.create(user=patient_user, name="Patient Synthetic", age=30, gender="Male",
                               phone="9811100010", status="Active")
        self.assertEqual(self.as_user(patient_user, self.hospital).delete(self.url).status_code, 403)
