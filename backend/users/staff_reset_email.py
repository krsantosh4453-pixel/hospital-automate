"""
Staff password reset by e-mailed one-time code, used while SMS (Twilio Verify)
is not configured or the account has no mobile number.

The code goes through the same two endpoints and screens as the SMS code
(users.views.staff_password_reset_request / _confirm). Only an HMAC of the
code is stored; it expires, allows a limited number of attempts and works
once. Callers never learn whether an account exists.
"""

import logging
import secrets

from django.conf import settings
from django.core.mail import send_mail
from django.utils import timezone

from notifications.models import OTPVerification

from .patient_auth import (
    OTP_ATTEMPT_LIMIT,
    OTP_TTL,
    _email_otp_matches,
    _too_many_requests,
    hash_email_otp,
)

logger = logging.getLogger(__name__)

PURPOSE = "staff_reset"
CHANNEL = "email"


def email_route_enabled():
    return bool(getattr(settings, "STAFF_PASSWORD_RESET_EMAIL", True))


def _address(user):
    return str(getattr(user, "email", "") or "").strip().lower()


def send_reset_code(user):
    """E-mail a fresh code to the staff account. Returns True when a message was sent."""
    address = _address(user)
    if not address or _too_many_requests(email=address, channel=CHANNEL):
        return False
    code = f"{secrets.randbelow(1000000):06d}"
    try:
        sent = send_mail(
            subject="Your password reset code",
            message=(
                f"Your password reset code is {code}. It expires in "
                f"{int(OTP_TTL.total_seconds() // 60)} minutes.\n\n"
                "If you did not ask to reset your password, ignore this email; your password stays the same."
            ),
            from_email=getattr(settings, "DEFAULT_FROM_EMAIL", None),
            recipient_list=[address],
            fail_silently=False,
        )
    except Exception:
        logger.warning("Staff password reset email could not be sent", exc_info=True)
        return False
    if not sent:
        return False
    OTPVerification.objects.filter(email__iexact=address, channel=CHANNEL, purpose=PURPOSE,
                                   is_verified=False).update(is_verified=True)  # one live code at a time
    OTPVerification.objects.create(
        email=address,
        channel=CHANNEL,
        purpose=PURPOSE,
        otp="",
        otp_hash=hash_email_otp(address, code),
        expires_at=timezone.now() + OTP_TTL,
    )
    return True


def has_live_code(user):
    address = _address(user)
    return bool(address) and OTPVerification.objects.filter(
        email__iexact=address, channel=CHANNEL, purpose=PURPOSE, is_verified=False,
        expires_at__gte=timezone.now(),
    ).exists()


def match_reset_code(user, code):
    """
    The outstanding code record when `code` is right and unexpired, else None.
    A wrong try counts toward the attempt limit. The code is not used up here:
    call consume() once the new password has been accepted.
    """
    address = _address(user)
    if not address or len(code) != 6:
        return None
    record = (
        OTPVerification.objects.filter(email__iexact=address, channel=CHANNEL, purpose=PURPOSE, is_verified=False)
        .order_by("-created_at")
        .first()
    )
    if record is None or record.expires_at < timezone.now() or record.attempts >= OTP_ATTEMPT_LIMIT:
        return None
    if not _email_otp_matches(record.otp_hash, address, code):
        record.attempts += 1
        record.save(update_fields=["attempts"])
        return None
    return record


def consume(record):
    """Spend the code so it cannot be used again."""
    updated = OTPVerification.objects.filter(pk=record.pk, is_verified=False).update(is_verified=True)
    return updated == 1
