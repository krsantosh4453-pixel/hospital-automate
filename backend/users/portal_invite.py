"""
Patient portal invitation for patients registered at the hospital desk.

While SMS is on hold, a desk-registered patient has no way into the portal:
their record carries no e-mail and self-registration refuses a known mobile
number. The front desk (patient present, identity checked) enters the
patient's e-mail and sends an invitation; the link goes only to that address,
never to the staff screen. Opening it and setting a password proves the
patient controls the address, so the e-mail counts as verified.

  POST /api/patients/{id}/portal-invite/      {email}    Receptionist or Admin
  GET  /api/auth/patient/portal-invite/<uid>/<token>/     who it is for
  POST /api/auth/patient/portal-invite/<uid>/<token>/     {password, confirm_password}
"""

import logging

from django.contrib.auth import get_user_model
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.tokens import default_token_generator
from django.core.exceptions import ValidationError as DjangoValidationError
from django.core.mail import send_mail
from django.core.validators import validate_email
from django.db import transaction
from django.utils.encoding import force_bytes
from django.utils.http import urlsafe_base64_encode
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from audit.services import record_audit

from .models import StaffProfile
from .staff_invite import INVALID_LINK, _invite_url, _invited_user, _unique_username

logger = logging.getLogger(__name__)
User = get_user_model()

EMAIL_NOT_USABLE = "This email address cannot be used for portal access."
ALREADY_ACTIVE = "This patient already has portal access and can sign in with their email and password."


def _invite_path(user):
    uid = urlsafe_base64_encode(force_bytes(user.pk))
    return f"/portal-invite/{uid}/{default_token_generator.make_token(user)}"


def _send(user, patient, hospital_name, url):
    try:
        send_mail(
            f"Your patient portal at {hospital_name}",
            (
                f"Hello {patient.name},\n\n"
                f"{hospital_name} has set up access to your patient portal, where you can see your "
                "appointments and released reports.\n"
                f"Set your password here:\n{url}\n\n"
                f"Then sign in with this email address ({user.email}) and your password.\n"
                "The link works once and expires in a few days. If you did not ask for this, ignore this email."
            ),
            None,
            [user.email],
        )
        return True
    except Exception:
        logger.warning("Patient portal invitation email could not be sent", exc_info=True)
        return False


def send_portal_invite(request, patient, hospital):
    """Create (or refresh) the patient's pending portal login and e-mail the set-password link."""
    email = str((request.data or {}).get("email") or "").strip().lower()
    try:
        validate_email(email)
    except DjangoValidationError:
        return Response({"email": "Enter a valid email address."}, status=status.HTTP_400_BAD_REQUEST)

    with transaction.atomic():
        user = patient.user
        if user is not None and (user.has_usable_password() or StaffProfile.objects.filter(user=user).exists()):
            return Response({"error": ALREADY_ACTIVE}, status=status.HTTP_409_CONFLICT)
        taken = User.objects.filter(email__iexact=email)
        if user is not None:
            taken = taken.exclude(pk=user.pk)
        if taken.exists():
            return Response({"email": EMAIL_NOT_USABLE}, status=status.HTTP_400_BAD_REQUEST)
        if user is None:
            first, _, last = (patient.name or "").partition(" ")
            user = User(username=_unique_username(email, patient.phone), email=email,
                        first_name=first[:150], last_name=last[:150])
            user.set_unusable_password()
            user.save()
            patient.user = user
            patient.email_verified = False
            patient.save(update_fields=["user", "email_verified"])
        elif user.email != email:
            user.email = email
            user.save(update_fields=["email"])

    emailed = _send(user, patient, hospital.name, _invite_url(request, _invite_path(user)))
    record_audit(request, "patients.portal_invite.sent", patient, hospital=hospital.pk,
                 details={"user": user.pk, "emailed": emailed})
    return Response(
        {
            "emailed": emailed,
            "email": email,
            "invite_pending": True,
            "message": (
                "Portal invitation sent. The patient sets a password from the link in the email."
                if emailed else
                "The invitation email could not be sent. Check the address or try again later."
            ),
        },
        status=status.HTTP_201_CREATED,
    )


def _invited_patient_user(uidb64, token):
    """The pending patient login for this link, or None (staff links are refused here)."""
    user = _invited_user(uidb64, token)
    if user is None or StaffProfile.objects.filter(user=user).exists():
        return None, None
    patient = getattr(user, "patient_account", None)
    if patient is None:
        return None, None
    return user, patient


@api_view(["GET", "POST"])
@permission_classes([AllowAny])
def accept_patient_portal_invite(request, uidb64, token):
    user, patient = _invited_patient_user(uidb64, token)
    if user is None:
        return Response({"error": INVALID_LINK}, status=status.HTTP_400_BAD_REQUEST)
    if request.method == "GET":
        return Response({"name": patient.name, "email": user.email})

    password = request.data.get("password") or ""
    if password != (request.data.get("confirm_password") or ""):
        return Response({"error": "Password and confirm password do not match."}, status=status.HTTP_400_BAD_REQUEST)
    try:
        validate_password(password, user=user)
    except DjangoValidationError as exc:
        return Response({"error": " ".join(exc.messages)}, status=status.HTTP_400_BAD_REQUEST)
    with transaction.atomic():
        user.set_password(password)
        user.save(update_fields=["password"])
        patient.email_verified = True
        patient.save(update_fields=["email_verified"])
    record_audit(request, "patients.portal_invite.accepted", patient, user=user)
    return Response({"message": "Password set. Sign in with your email address and password.", "email": user.email})
