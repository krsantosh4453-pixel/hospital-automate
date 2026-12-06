"""
E-mail routes while SMS (Twilio) is on hold:

- Staff password reset sends a one-time code by e-mail when SMS is not
  configured (or the account has no mobile), through the same two endpoints
  and screens as the SMS code.
- A receptionist or Admin sends a desk-registered patient a portal
  invitation; the patient sets a password from the e-mailed link and then
  signs in with e-mail and password.
"""

import re
from datetime import timedelta
from unittest import mock

from django.contrib.auth import get_user_model
from django.core import mail
from django.core.cache import cache
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from hospital.models import Hospital
from notifications.models import OTPVerification
from patients.models import Patient
from users.models import StaffHospitalMembership, StaffProfile, StaffRole
from users.twilio_verify import VerifyResult

User = get_user_model()
STRONG = "Ward-Round-2026!"
NEW_PASSWORD = "Another-Strong-Pass-9"
GENERIC = "If an active staff account matches, a code was sent to its registered mobile number or email address."


class NoSms:
    """Twilio Verify on hold."""

    def __init__(self):
        self.sent = []

    def is_configured(self):
        return False

    def start_verification(self, phone, channel="sms"):  # pragma: no cover - must not be called
        self.sent.append(phone)
        return VerifyResult(ok=False, message="not configured")

    def check_verification(self, phone, code):  # pragma: no cover - must not be called
        return VerifyResult(ok=False, message="not configured")


class Sms(NoSms):
    def is_configured(self):
        return True

    def start_verification(self, phone, channel="sms"):
        self.sent.append(phone)
        return VerifyResult(ok=True, message="sent")


def make_staff(username, hospital, role, email="", phone="9000000010"):
    user = User.objects.create_user(username=username, password=STRONG, email=email)
    profile = StaffProfile.objects.create(user=user, role=role, employee_id=f"EMP-{username}",
                                          phone=phone, is_active_staff=True)
    StaffHospitalMembership.objects.create(staff=profile, hospital=hospital, role=role, is_active=True)
    return user


def code_from(message):
    return re.search(r"\b(\d{6})\b", message.body).group(1)


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class StaffPasswordResetByEmailTests(TestCase):
    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.hospital = Hospital.objects.create(name="City Care", is_active=True)
        self.user = make_staff("desk.one", self.hospital, StaffRole.RECEPTIONIST, email="desk.one@example.test")
        self.sms = NoSms()
        patcher = mock.patch("users.views.get_twilio_verify_service", return_value=self.sms)
        patcher.start()
        self.addCleanup(patcher.stop)

    def request_reset(self, username="desk.one"):
        return self.client.post("/api/auth/password/reset/", {"username": username}, format="json")

    def confirm(self, code, username="desk.one", password=NEW_PASSWORD):
        return self.client.post("/api/auth/password/reset/confirm/",
                                {"username": username, "code": code, "new_password": password}, format="json")

    def test_code_is_emailed_when_sms_is_not_configured(self):
        resp = self.request_reset()
        self.assertEqual(resp.status_code, 200, resp.content)
        self.assertEqual(resp.json()["message"], GENERIC)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].to, ["desk.one@example.test"])
        code = code_from(mail.outbox[0])
        self.assertNotIn(code, resp.content.decode())
        record = OTPVerification.objects.get(email="desk.one@example.test", purpose="staff_reset")
        self.assertEqual(record.otp, "")  # only a hash is stored
        self.assertNotIn(code, record.otp_hash)

    def test_unknown_account_gets_the_same_answer_and_no_mail(self):
        known = self.request_reset()
        cache.clear()
        unknown = self.request_reset("nobody")
        self.assertEqual((known.status_code, unknown.status_code), (200, 200))
        self.assertEqual(known.json(), unknown.json())
        self.assertEqual(len(mail.outbox), 1)

    def test_patient_account_gets_no_staff_reset_mail(self):
        patient_user = User.objects.create_user(username="pat", password=STRONG, email="pat@example.test")
        Patient.objects.create(user=patient_user, name="Pat", phone="9111111111", email_verified=True)
        resp = self.request_reset("pat@example.test")
        self.assertEqual(resp.json()["message"], GENERIC)
        self.assertEqual(mail.outbox, [])

    def test_staff_without_email_gets_no_mail(self):
        make_staff("no.mail", self.hospital, StaffRole.NURSE, email="", phone="9000000011")
        resp = self.request_reset("no.mail")
        self.assertEqual(resp.json()["message"], GENERIC)
        self.assertEqual(mail.outbox, [])

    def test_correct_code_sets_password_once_and_signs_out_everywhere(self):
        old_refresh = RefreshToken.for_user(self.user)
        self.request_reset()
        code = code_from(mail.outbox[0])
        weak = self.confirm(code, password="123")
        self.assertEqual(weak.status_code, 400)
        ok = self.confirm(code)
        self.assertEqual(ok.status_code, 200, ok.content)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password(NEW_PASSWORD))
        refresh = self.client.post("/api/auth/token/refresh/", {"refresh": str(old_refresh)}, format="json")
        self.assertEqual(refresh.status_code, 401)
        again = self.confirm(code, password="Third-Strong-Pass-7")
        self.assertEqual(again.status_code, 400)

    def test_wrong_code_is_refused_and_attempts_are_limited(self):
        self.request_reset()
        code = code_from(mail.outbox[0])
        wrong = "000000" if code != "000000" else "111111"
        for _ in range(5):
            self.assertEqual(self.confirm(wrong).status_code, 400)
        cache.clear()  # past the per-identifier lockout; the code itself must now be spent
        self.assertEqual(self.confirm(code).status_code, 400)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password(STRONG))

    def test_expired_code_is_refused(self):
        self.request_reset()
        code = code_from(mail.outbox[0])
        OTPVerification.objects.filter(purpose="staff_reset").update(expires_at=timezone.now() - timedelta(seconds=1))
        self.assertEqual(self.confirm(code).status_code, 400)

    def test_code_for_one_account_does_not_reset_another(self):
        make_staff("desk.two", self.hospital, StaffRole.RECEPTIONIST, email="desk.two@example.test", phone="9000000012")
        self.request_reset()
        code = code_from(mail.outbox[0])
        self.assertEqual(self.confirm(code, username="desk.two").status_code, 400)

    @override_settings(STAFF_PASSWORD_RESET_EMAIL=False)
    def test_without_sms_and_with_email_route_off_reset_is_unavailable(self):
        resp = self.request_reset()
        self.assertEqual(resp.status_code, 503)
        self.assertEqual(mail.outbox, [])

    def test_sms_is_used_when_configured(self):
        sms = Sms()
        with mock.patch("users.views.get_twilio_verify_service", return_value=sms):
            resp = self.request_reset()
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(sms.sent, ["9000000010"])
        self.assertEqual(mail.outbox, [])


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend", FRONTEND_URL="https://hms.test")
class PatientPortalInviteTests(TestCase):
    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.hospital = Hospital.objects.create(name="City Care", is_active=True)
        self.other = Hospital.objects.create(name="Other Care", is_active=True)
        self.desk = make_staff("desk", self.hospital, StaffRole.RECEPTIONIST, phone="9000000020")
        self.patient = Patient.objects.create(name="Asha Rao", phone="9000000041", hospital=self.hospital)

    def invite(self, user=None, email="asha@example.test", patient=None, hospital=None):
        self.client.force_authenticate(user=user or self.desk)
        hospital = hospital or self.hospital
        patient = patient or self.patient
        return self.client.post(f"/api/patients/{patient.id}/portal-invite/?hospital={hospital.id}",
                                {"email": email}, format="json", HTTP_X_HOSPITAL_ID=str(hospital.id))

    def link(self):
        return re.search(r"https://hms\.test/portal-invite/([^/\s]+)/([^/\s]+)", mail.outbox[-1].body).groups()

    def accept(self, uid, token, password=STRONG, confirm=None):
        anon = APIClient()
        return anon.post(f"/api/auth/patient/portal-invite/{uid}/{token}/",
                         {"password": password, "confirm_password": confirm or password}, format="json")

    def test_receptionist_sends_invite_by_email_only(self):
        resp = self.invite()
        self.assertEqual(resp.status_code, 201, resp.content)
        self.assertTrue(resp.json()["emailed"])
        self.assertNotIn("portal-invite", resp.content.decode())  # the link goes to the patient only
        self.patient.refresh_from_db()
        self.assertIsNotNone(self.patient.user)
        self.assertEqual(self.patient.user.email, "asha@example.test")
        self.assertFalse(self.patient.user.has_usable_password())
        self.assertEqual(mail.outbox[0].to, ["asha@example.test"])
        self.assertIn("City Care", mail.outbox[0].body)

    def test_patient_sets_password_from_link_then_signs_in(self):
        self.invite()
        uid, token = self.link()
        info = APIClient().get(f"/api/auth/patient/portal-invite/{uid}/{token}/")
        self.assertEqual(info.status_code, 200)
        self.assertEqual(info.json()["email"], "asha@example.test")
        mismatch = self.accept(uid, token, confirm="Different-Pass-1")
        self.assertEqual(mismatch.status_code, 400)
        ok = self.accept(uid, token)
        self.assertEqual(ok.status_code, 200, ok.content)
        self.patient.refresh_from_db()
        self.assertTrue(self.patient.email_verified)
        login = APIClient().post("/api/auth/patient/login/", {"email": "asha@example.test", "password": STRONG},
                                 format="json")
        self.assertEqual(login.status_code, 200, login.content)
        self.assertEqual(self.accept(uid, token, password="Second-Pass-2026!").status_code, 400)

    def test_resend_while_pending_and_refused_once_active(self):
        self.invite()
        again = self.invite(email="asha.new@example.test")
        self.assertEqual(again.status_code, 201, again.content)
        self.patient.refresh_from_db()
        self.assertEqual(self.patient.user.email, "asha.new@example.test")
        uid, token = self.link()
        self.assertEqual(self.accept(uid, token).status_code, 200)
        done = self.invite(email="asha.new@example.test")
        self.assertEqual(done.status_code, 409)

    def test_email_already_used_is_refused(self):
        User.objects.create_user(username="someone", password=STRONG, email="taken@example.test")
        resp = self.invite(email="taken@example.test")
        self.assertEqual(resp.status_code, 400)
        self.assertEqual(mail.outbox, [])
        self.patient.refresh_from_db()
        self.assertIsNone(self.patient.user)

    def test_invalid_email_is_refused(self):
        self.assertEqual(self.invite(email="not-an-email").status_code, 400)
        self.assertEqual(self.invite(email="").status_code, 400)

    def test_only_front_desk_and_admin_may_invite(self):
        for role in (StaffRole.DOCTOR, StaffRole.NURSE, StaffRole.LAB_STAFF, StaffRole.PHARMACIST):
            user = make_staff(f"r.{role}".replace(" ", ""), self.hospital, role, phone="9000000030")
            self.assertEqual(self.invite(user=user).status_code, 403, role)
        admin = make_staff("adm", self.hospital, StaffRole.ADMIN, phone="9000000031")
        self.assertEqual(self.invite(user=admin).status_code, 201)

    def test_other_hospital_cannot_invite_this_patient(self):
        other_desk = make_staff("desk.b", self.other, StaffRole.RECEPTIONIST, phone="9000000032")
        resp = self.invite(user=other_desk, hospital=self.other)
        self.assertIn(resp.status_code, (403, 404))
        self.assertEqual(mail.outbox, [])

    def test_staff_invite_link_does_not_work_here_and_vice_versa(self):
        staff_user = User.objects.create_user(username="invited.staff", email="staff@example.test")
        staff_user.set_unusable_password()
        staff_user.save()
        StaffProfile.objects.create(user=staff_user, role=StaffRole.NURSE, employee_id="EMP-inv", is_active_staff=True)
        from django.contrib.auth.tokens import default_token_generator
        from django.utils.encoding import force_bytes
        from django.utils.http import urlsafe_base64_encode
        uid = urlsafe_base64_encode(force_bytes(staff_user.pk))
        self.assertEqual(self.accept(uid, default_token_generator.make_token(staff_user)).status_code, 400)

        self.invite()
        p_uid, p_token = self.link()
        staff_accept = APIClient().post(f"/api/auth/staff/invite/{p_uid}/{p_token}/",
                                        {"password": STRONG, "confirm_password": STRONG}, format="json")
        self.assertEqual(staff_accept.status_code, 400)

    def test_tampered_token_is_refused(self):
        self.invite()
        uid, token = self.link()
        self.assertEqual(self.accept(uid, token[:-2] + "zz").status_code, 400)
