import hmac
import logging
import uuid

from django.conf import settings
from django.contrib.auth import authenticate
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.models import User
from django.core.exceptions import ValidationError
from django.core.validators import validate_email
from django.db import transaction
from rest_framework.decorators import api_view, permission_classes
from rest_framework.response import Response
from rest_framework import status
from rest_framework.permissions import IsAuthenticated, AllowAny
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.exceptions import TokenError

from config.auth_cookies import REFRESH_COOKIE, clear_auth_cookies

logger = logging.getLogger(__name__)

from .models import DeviceSession, GoogleAccount, StaffProfile, StaffHospitalMembership, StaffRole
from patients.models import Patient, age_from_dob
from patients.self_registration import (
    hospital_for_self_registration, join_hospital, parse_date_of_birth, self_registration_hospitals,
)
from patients.uhid import ensure_uhid
from config.hospital_time import hospital_today
from rest_framework.exceptions import ValidationError as DRFValidationError
from .patient_auth import (
    authenticate_patient_email,
    authenticate_patient_identifier,
    issue_login_tokens,
    link_google_patient,
    normalize_phone,
    patient_payload,
    request_patient_otp,
    send_email_otp,
    verify_email_otp,
    verify_google_identity,
    verify_patient_otp,
)
from .sms import SMSService
from .twilio_verify import get_twilio_verify_service
from .tokens import issue_session_tokens, revoke_all_sessions, revoke_sessions, session_id_of
from . import security
from . import staff_reset_email
from audit.services import record_audit


def _auth_response(user, patient=None, extra=None, request=None):
    staff_data = _get_staff_data(user)
    if staff_data and patient is None:
        payload = {
            **issue_session_tokens(user, request, account_type="staff"),
            "account_type": "staff",
            "user": staff_data,
            "roles": staff_data["roles"],
            "hospitals": staff_data["hospitals"],
        }
    else:
        payload = {
            "account_type": "patient",
            "role": "Patient",
            "user": {
                "id": user.id,
                "username": user.username,
                "email": user.email,
                "name": patient.name if patient else user.get_full_name(),
            },
            "patient": patient_payload(patient) if patient else None,
            **issue_login_tokens(user, patient, request),
        }
    if extra:
        payload.update(extra)
    return payload


@api_view(["POST"])
@permission_classes([AllowAny])
def google_login(request):
    token = request.data.get("credential")

    if not token:
        return Response(
            {"error": "Google credential is required."},
            status=status.HTTP_400_BAD_REQUEST
        )

    google_data = verify_google_identity(token)
    if not google_data:
        return Response(
            {"error": "Google authentication failed."},
            status=status.HTTP_401_UNAUTHORIZED,
        )

    google_id = google_data.get("sub")
    email = (google_data.get("email") or "").strip().lower()
    name = google_data.get("name", "") or ""
    picture = google_data.get("picture", "") or ""

    try:
        google_account = GoogleAccount.objects.filter(google_id=google_id).first()
        if google_account:
            user = google_account.user
        else:
            user = User.objects.filter(email__iexact=email).first() if email else None
            if user is None and email:
                user = User.objects.filter(username__iexact=email).first()

        # Google sign-in is for patients. Staff must pass the password and SMS
        # OTP steps, so a staff account (active or pending) is never linked to a
        # Google identity or issued tokens here.
        if user is not None and StaffProfile.objects.filter(user=user).exists():
            return Response(
                {"error": "Staff accounts must sign in with username, password and the SMS code."},
                status=status.HTTP_403_FORBIDDEN,
            )

        if google_account:
            google_account.email = email or google_account.email
            google_account.name = name or google_account.name
            google_account.picture = picture or google_account.picture
            google_account.save()
        else:
            if user is None:
                user = User.objects.create_user(
                    username=_unique_username(email, ""),
                    email=email,
                    password=uuid.uuid4().hex,
                    first_name=name[:150],
                )
                user.set_unusable_password()
                user.save(update_fields=["password"])
            google_account = GoogleAccount.objects.create(
                user=user,
                google_id=google_id,
                email=email,
                name=name,
                picture=picture,
            )

        patient = link_google_patient(user, name, email)
        if google_account.patient_id != patient.id:
            google_account.patient = patient
            google_account.save(update_fields=["patient"])

        return Response({
            "status": "success",
            "message": "Google login successful.",
            **_auth_response(user, patient, request=request, extra={
                "user": {
                    "id": user.id,
                    "email": user.email,
                    "name": google_account.name or user.first_name,
                    "picture": google_account.picture,
                }
            }),
        })
    except Exception:
        return Response(
            {"error": "Google authentication failed."},
            status=status.HTTP_401_UNAUTHORIZED,
        )


def _get_staff_data(user):
    """Helper to build staff data with roles and hospitals."""
    try:
        staff_profile = user.staff_profile
    except StaffProfile.DoesNotExist:
        return None

    if not staff_profile.is_active_staff:
        return None

    # Get active hospital memberships
    memberships = StaffHospitalMembership.objects.filter(
        staff=staff_profile,
        is_active=True
    ).select_related("hospital", "department")

    # Authorization uses membership roles only (see users.permissions.get_user_roles);
    # staff_role below is the profile's display default.
    roles = []
    hospitals = []

    for membership in memberships:
        if membership.role not in roles:
            roles.append(membership.role)
        hospitals.append({
            "id": membership.hospital.id,
            "name": membership.hospital.name,
            "role": membership.role,
            "department": membership.department.name if membership.department else None,
        })

    return {
        "id": user.id,
        "username": user.username,
        "email": user.email,
        "first_name": user.first_name,
        "last_name": user.last_name,
        "staff_role": staff_profile.role,
        "employee_id": staff_profile.employee_id,
        "phone": staff_profile.phone,
        "roles": roles,
        "hospitals": hospitals,
    }


LOCKED_OUT_MESSAGE = "Too many failed sign-in attempts. Try again in 15 minutes or reset your password."


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_login(request):
    """
    Staff login with username/email and password.
    Returns JWT access and refresh tokens with user info, roles, and hospitals.
    """
    username = request.data.get("username") or request.data.get("email")
    password = request.data.get("password")

    if not username or not password:
        return Response(
            {"error": "Username/email and password are required."},
            status=status.HTTP_400_BAD_REQUEST
        )

    # S-L2: count failures per account, not per typed identifier, so the
    # username and the email of one account share a single budget.
    lockout_keys = security.staff_login_keys(username)
    if security.any_locked_out(lockout_keys):
        record_audit(request, "auth.staff_login.locked", details={"username": str(username)[:150]})
        return Response(
            {"error": LOCKED_OUT_MESSAGE},
            status=status.HTTP_429_TOO_MANY_REQUESTS,
        )

    # Authenticate using Django's authenticate (supports username or email)
    user = authenticate(request, username=username, password=password)

    if user is None:
        security.record_failures(lockout_keys)
        record_audit(request, "auth.staff_login.failed", details={"username": str(username)[:150]})
        return Response(
            {"error": "Invalid credentials."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    if not user.is_active:
        return Response(
            {"error": "Account is disabled."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    # Check if user has staff profile
    staff_data = _get_staff_data(user)
    if staff_data is None:
        return Response(
            {"error": "Not authorized as staff."},
            status=status.HTTP_403_FORBIDDEN
        )

    if security.otp_required_for_staff():
        return Response(
            {"error": "This hospital requires a one-time code. Use the OTP sign-in.", "otp_required": True},
            status=status.HTTP_403_FORBIDDEN,
        )

    security.clear_login_failures(username, user)
    record_audit(request, "auth.staff_login.success", user=user)

    # Generate JWT tokens
    tokens = issue_session_tokens(user, request, account_type="staff")

    return Response({
        **tokens,
        "user": staff_data,
        "roles": staff_data["roles"],
        "hospitals": staff_data["hospitals"],
    })


def _staff_otp_available():
    """SMS one-time codes can be sent from this server (an account may still lack a phone)."""
    if getattr(settings, "OTP_PROVIDER", "twilio") != "twilio":
        return False
    return get_twilio_verify_service().is_configured()


@api_view(["GET"])
@permission_classes([AllowAny])
def staff_login_options(request):
    """
    GET /api/auth/staff/login/options/ - how staff sign in on this server, so
    the sign-in page skips the OTP step when it can only fail (final E2E
    finding: every login called otp/start and got 400/503 first). Only two
    booleans; no provider or account details. The login endpoints still
    enforce the policy (staff_login refuses a password when OTP is required).
    """
    return Response({
        "otp_required": security.otp_required_for_staff(),
        "otp_available": _staff_otp_available(),
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_login_start_otp(request):
    """
    Staff login step 1: Validate credentials and start OTP verification.
    Returns otp_required: true and a temporary auth state if credentials are valid.
    """
    username = request.data.get("username") or request.data.get("email")
    password = request.data.get("password")

    if not username or not password:
        return Response(
            {"error": "Username/email and password are required."},
            status=status.HTTP_400_BAD_REQUEST
        )

    # S-L2: count failures per account, not per typed identifier, so the
    # username and the email of one account share a single budget.
    lockout_keys = security.staff_login_keys(username)
    if security.any_locked_out(lockout_keys):
        record_audit(request, "auth.staff_login.locked", details={"username": str(username)[:150]})
        return Response(
            {"error": LOCKED_OUT_MESSAGE},
            status=status.HTTP_429_TOO_MANY_REQUESTS,
        )

    user = authenticate(request, username=username, password=password)

    if user is None:
        security.record_failures(lockout_keys)
        record_audit(request, "auth.staff_login.failed", details={"username": str(username)[:150]})
        return Response(
            {"error": "Invalid credentials."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    if not user.is_active:
        return Response(
            {"error": "Account is disabled."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    staff_data = _get_staff_data(user)
    if staff_data is None:
        return Response(
            {"error": "Not authorized as staff."},
            status=status.HTTP_403_FORBIDDEN
        )
    security.clear_login_failures(username, user)

    # otp_unavailable tells the sign-in page to fall back to the password
    # login, which itself refuses when STAFF_LOGIN_REQUIRE_OTP is on.
    phone = staff_data.get("phone")
    if not phone:
        return Response(
            {"error": "No mobile number registered for this staff account.", "otp_unavailable": True},
            status=status.HTTP_400_BAD_REQUEST
        )

    normalized_phone = normalize_phone(phone)
    if not normalized_phone:
        return Response(
            {"error": "Invalid mobile number format."},
            status=status.HTTP_400_BAD_REQUEST
        )

    otp_provider = getattr(settings, "OTP_PROVIDER", "twilio")
    if otp_provider != "twilio":
        return Response(
            # e.g. OTP_PROVIDER=console in a development .env: no SMS is ever sent.
            {"error": "SMS OTP is turned off on this server (OTP_PROVIDER is not 'twilio').", "otp_unavailable": True},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    verify_service = get_twilio_verify_service()
    if not verify_service.is_configured():
        return Response(
            {"error": "Twilio Verify is not configured.", "otp_unavailable": True},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    result = verify_service.start_verification(normalized_phone, channel="sms")
    if not result.ok:
        return Response(
            {"error": result.message},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    masked_phone = f"******{normalized_phone[-4:]}" if len(normalized_phone) >= 4 else "****"
    return Response({
        "otp_required": True,
        "message": f"OTP sent to your registered mobile number ({masked_phone}).",
        # The verify/resend steps need this signed proof of the password step.
        "challenge": security.issue_otp_challenge(user),
        "user_id": user.id,
        "staff_role": staff_data["staff_role"],
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_otp_verify(request):
    """
    Staff login step 2: Verify OTP and issue JWT tokens.
    """
    challenge = request.data.get("challenge")
    user_id = security.read_otp_challenge(challenge)
    otp = request.data.get("otp")

    # A challenge signs in once (Phase 3); a wrong code leaves it usable, up to
    # the lockout below.
    if not user_id or not otp or security.otp_challenge_used(challenge):
        return Response(
            {"error": "Sign-in session expired or invalid. Enter your password again."},
            status=status.HTTP_400_BAD_REQUEST
        )

    try:
        user = User.objects.get(id=user_id, is_active=True)
    except User.DoesNotExist:
        return Response(
            {"error": "Invalid user."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    staff_data = _get_staff_data(user)
    if staff_data is None:
        return Response(
            {"error": "Not authorized as staff."},
            status=status.HTTP_403_FORBIDDEN
        )

    phone = staff_data.get("phone")
    if not phone:
        return Response(
            {"error": "No mobile number registered for this staff account."},
            status=status.HTTP_400_BAD_REQUEST
        )

    normalized_phone = normalize_phone(phone)
    if not normalized_phone:
        return Response(
            {"error": "Invalid mobile number format."},
            status=status.HTTP_400_BAD_REQUEST
        )

    verify_service = get_twilio_verify_service()
    if not verify_service.is_configured():
        return Response(
            {"error": "Twilio Verify is not configured."},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    otp_key = f"staff-otp:{user.pk}"
    if security.is_locked_out(otp_key):
        return Response(
            {"error": "Too many wrong codes. Sign in again in 15 minutes."},
            status=status.HTTP_429_TOO_MANY_REQUESTS,
        )
    result = verify_service.check_verification(normalized_phone, otp)
    if not result.ok:
        security.record_failure(otp_key)
        code = status.HTTP_401_UNAUTHORIZED
        if "too many" in result.message.lower() or "rate limit" in result.message.lower():
            code = status.HTTP_429_TOO_MANY_REQUESTS
        record_audit(request, "auth.staff_otp.failed", user=user)
        return Response(
            {"error": result.message},
            status=code
        )

    security.clear_failures(otp_key)
    if not security.consume_otp_challenge(challenge):
        return Response(
            {"error": "Sign-in session expired or invalid. Enter your password again."},
            status=status.HTTP_400_BAD_REQUEST
        )
    record_audit(request, "auth.staff_login.success", user=user, details={"method": "otp"})
    tokens = issue_session_tokens(user, request, account_type="staff")

    return Response({
        **tokens,
        "user": staff_data,
        "roles": staff_data["roles"],
        "hospitals": staff_data["hospitals"],
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_otp_resend(request):
    """
    Resend OTP for staff login with cooldown and rate limiting.
    """
    user_id = security.read_otp_challenge(request.data.get("challenge"))

    if not user_id:
        return Response(
            {"error": "Sign-in session expired or invalid. Enter your password again."},
            status=status.HTTP_400_BAD_REQUEST
        )

    try:
        user = User.objects.get(id=user_id, is_active=True)
    except User.DoesNotExist:
        return Response(
            {"error": "Invalid user."},
            status=status.HTTP_401_UNAUTHORIZED
        )

    staff_data = _get_staff_data(user)
    if staff_data is None:
        return Response(
            {"error": "Not authorized as staff."},
            status=status.HTTP_403_FORBIDDEN
        )

    phone = staff_data.get("phone")
    if not phone:
        return Response(
            {"error": "No mobile number registered for this staff account."},
            status=status.HTTP_400_BAD_REQUEST
        )

    normalized_phone = normalize_phone(phone)
    if not normalized_phone:
        return Response(
            {"error": "Invalid mobile number format."},
            status=status.HTTP_400_BAD_REQUEST
        )

    from notifications.models import OTPVerification
    from django.utils import timezone
    from datetime import timedelta

    cooldown = timedelta(seconds=60)
    recent = OTPVerification.objects.filter(
        phone=normalized_phone,
        channel="sms",
        created_at__gte=timezone.now() - cooldown
    ).first()

    if recent:
        return Response(
            {"error": "Please wait before requesting another OTP."},
            status=status.HTTP_429_TOO_MANY_REQUESTS
        )

    verify_service = get_twilio_verify_service()
    if not verify_service.is_configured():
        return Response(
            {"error": "Twilio Verify is not configured."},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    result = verify_service.start_verification(normalized_phone, channel="sms")
    if not result.ok:
        return Response(
            {"error": result.message},
            status=status.HTTP_503_SERVICE_UNAVAILABLE
        )

    masked_phone = f"******{normalized_phone[-4:]}" if len(normalized_phone) >= 4 else "****"
    return Response({
        "message": f"OTP resent to your registered mobile number ({masked_phone}).",
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_logout(request):
    """
    Logout - blacklists the refresh token (from the body, or the browser's
    httpOnly cookie) and clears the session cookies. Open to anonymous
    callers because an expired access token must not keep cookies alive;
    holding the refresh token is what proves the session.
    """
    from_cookie = "refresh" not in request.data
    refresh_token = request.data.get("refresh") or request.COOKIES.get(REFRESH_COOKIE)

    if not refresh_token:
        response = Response(
            {"error": "Refresh token is required."},
            status=status.HTTP_400_BAD_REQUEST
        )
        clear_auth_cookies(response)
        return response

    # Sign the device out first: a stale (already rotated) token still names
    # its session, even though it can no longer be blacklisted.
    session_id = session_id_of(refresh_token)
    if session_id is not None:
        revoke_sessions(DeviceSession.objects.filter(pk=session_id), "signed out")
    try:
        RefreshToken(refresh_token).blacklist()
        response = Response({"message": "Successfully logged out."})
    except TokenError:
        response = Response(
            {"error": "Invalid or expired refresh token."},
            status=status.HTTP_400_BAD_REQUEST
        )
        if from_cookie:
            # A stale cookie still means "signed out" for the browser.
            response = Response({"message": "Successfully logged out."})
    clear_auth_cookies(response)
    return response


@api_view(["GET"])
@permission_classes([IsAuthenticated])
def staff_me(request):
    """
    Get current authenticated staff user info with roles and hospitals.
    """
    staff_data = _get_staff_data(request.user)

    if staff_data is None:
        return Response(
            {"error": "Not authorized as staff."},
            status=status.HTTP_403_FORBIDDEN
        )

    return Response({
        "user": staff_data,
        "roles": staff_data["roles"],
        "hospitals": staff_data["hospitals"],
    })


SELF_REGISTER_ROLES = {
    "Patient",
    "Admin",
}

# Staff join a hospital only by its invitation (users/staff_invite.py).
INVITE_ONLY_ROLES = {
    StaffRole.DOCTOR,
    StaffRole.NURSE,
    StaffRole.COMPOUNDER,
    StaffRole.RECEPTIONIST,
}


def _patient_hospitals_payload(patient):
    """The hospitals a patient is registered at, with the UHID each one issued."""
    return [
        {"id": m.hospital_id, "name": m.hospital.name, "uhid": m.uhid}
        for m in patient.hospital_memberships.filter(is_active=True).select_related("hospital").order_by("hospital__name")
    ]


@api_view(["GET"])
@permission_classes([AllowAny])
def patient_hospitals(request):
    """
    GET /api/auth/patient/hospitals/ — hospitals a patient may choose at sign-up
    or join from the app (active, accepting self-registration). Names only.
    """
    return Response([
        {"id": h.pk, "name": h.name, "city": h.city}
        for h in self_registration_hospitals()
    ])


@api_view(["POST"])
@permission_classes([IsAuthenticated])
def patient_join_hospital(request):
    """
    POST /api/auth/patient/hospitals/join/ {"hospital": id} — the signed-in
    patient registers at a hospital and gets its UHID (BUG-01). Repeating it
    returns the same membership. A family member with view-only access cannot.
    """
    from .permissions import get_linked_patient
    from .proxy_access import get_proxy_grant

    patient = get_linked_patient(request.user)
    if patient is None or get_proxy_grant(request.user) is not None:
        return Response({"error": "Only the patient can register at a hospital."}, status=status.HTTP_403_FORBIDDEN)
    try:
        membership, created = join_hospital(patient, (request.data or {}).get("hospital"))
    except DRFValidationError as exc:
        return Response({"error": str(exc.detail.get("hospital", ["Choose a hospital."])[0])},
                        status=status.HTTP_400_BAD_REQUEST)
    if created:
        record_audit(request, "patients.self_registration.join", patient, hospital=membership.hospital_id,
                     details={"uhid": membership.uhid})
    return Response(
        {"hospital": membership.hospital_id, "uhid": membership.uhid, "created": created,
         "hospitals": _patient_hospitals_payload(patient)},
        status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
    )


def _unique_username(email, phone):
    if email:
        base = email.split("@")[0][:80]
    elif phone:
        base = f"user_{phone}"
    else:
        base = f"user_{uuid.uuid4().hex[:8]}"

    username = base
    suffix = 1
    while User.objects.filter(username=username).exists():
        username = f"{base}_{suffix}"
        suffix += 1
    return username


REGISTRATION_UNAVAILABLE = (
    "We could not create an account with these details. If you already have an account, "
    "sign in or reset your password."
)


@api_view(["POST"])
@permission_classes([AllowAny])
def register_account(request):
    """
    Public registration. Privileged roles are never granted from the
    frontend selector alone:
    - Patient: self-registration, active immediately
    - Doctor/Nurse/Compounder/Receptionist: refused; a hospital invites them
    - Admin: requires ADMIN_INVITE_CODE; otherwise rejected. A new Admin
      belongs to no hospital and can only create one.
    """
    data = request.data or {}
    requested_role = str(data.get("role") or "Patient").strip()
    full_name = str(data.get("full_name") or data.get("name") or "").strip()
    email = str(data.get("email") or "").strip().lower()
    phone = str(data.get("phone") or data.get("mobile") or "").strip()
    password = data.get("password") or ""
    confirm_password = data.get("confirm_password") or data.get("password_confirm") or ""

    if requested_role in INVITE_ONLY_ROLES:
        return Response(
            {"error": "Staff accounts are created by your hospital. Ask its administrator for an invitation."},
            status=status.HTTP_403_FORBIDDEN,
        )

    if requested_role not in SELF_REGISTER_ROLES:
        return Response(
            {"error": "Invalid role selection."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if not full_name:
        return Response(
            {"error": "Full name is required."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if not phone or len("".join(ch for ch in phone if ch.isdigit())) < 10:
        return Response(
            {"error": "A valid 10-digit mobile number is required."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if not password or len(str(password)) < 8:
        return Response(
            {"error": "Password must be at least 8 characters."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if str(password) != str(confirm_password):
        return Response(
            {"error": "Password and confirm password do not match."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if requested_role == "Patient":
        if not email:
            return Response(
                {"error": "A valid email address is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            validate_email(email)
        except ValidationError:
            return Response(
                {"error": "A valid email address is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )

    # S-L4: one message whichever detail is taken, so the form no longer says
    # whether a given email or a given mobile number has an account. The route
    # is also rate limited per address (config.middleware.ratelimit).
    normalized_phone = normalize_phone(phone)
    if (
        (email and User.objects.filter(email__iexact=email).exists())
        or Patient.objects.filter(phone__endswith=normalized_phone).exists()
    ):
        return Response(
            {"error": REGISTRATION_UNAVAILABLE},
            status=status.HTTP_400_BAD_REQUEST,
        )

    name_parts = full_name.split(" ", 1)
    first_name = name_parts[0][:150]
    last_name = name_parts[1][:150] if len(name_parts) > 1 else ""

    try:
        validate_password(
            str(password),
            user=User(username=email or phone, email=email, first_name=first_name, last_name=last_name),
        )
    except ValidationError as exc:
        return Response(
            {"error": " ".join(exc.messages)},
            status=status.HTTP_400_BAD_REQUEST,
        )

    if requested_role == "Admin":
        expected = (getattr(settings, "ADMIN_INVITE_CODE", "") or "").strip()
        invite = str(data.get("invite_code") or data.get("admin_invite_code") or "").strip()
        if not expected or not hmac.compare_digest(invite.encode(), expected.encode()):
            return Response(
                {
                    "error": (
                        "Admin accounts cannot be self-registered. "
                        "Use an admin invitation code or ask an existing administrator."
                    )
                },
                status=status.HTTP_403_FORBIDDEN,
            )

    # BUG-04: the date of birth is required, so no patient is stored with a
    # made-up age. BUG-01: the hospital chosen at sign-up is joined at once.
    dob_raw = data.get("date_of_birth") or data.get("dob") or ""
    dob_value = None
    join_at = None
    if requested_role == "Patient":
        try:
            dob_value = parse_date_of_birth(dob_raw, hospital_today())
            if data.get("hospital") not in (None, ""):
                join_at = hospital_for_self_registration(data.get("hospital"))
        except DRFValidationError as exc:
            message = next(iter(exc.detail.values()))
            return Response(
                {"error": str(message[0] if isinstance(message, list) else message)},
                status=status.HTTP_400_BAD_REQUEST,
            )

    created_patient = None
    try:
        with transaction.atomic():
            user = User.objects.create_user(
                username=_unique_username(email, phone),
                email=email,
                password=password,
                first_name=first_name,
                last_name=last_name,
            )

            if requested_role == "Patient":
                gender = str(data.get("gender") or "Other").strip() or "Other"
                created_patient = Patient.objects.create(
                    user=user,
                    name=full_name[:100],
                    age=age_from_dob(dob_value),
                    gender=gender[:20],
                    phone=normalized_phone[:15],
                    address=str(data.get("address") or ""),
                    date_of_birth=dob_value,
                    doctor="",
                    email_verified=False,
                    phone_verified=False,
                    status="Active",
                )
                if join_at is not None:
                    membership, _ = ensure_uhid(created_patient, join_at)
                    record_audit(request, "patients.self_registration.join", created_patient,
                                 hospital=join_at.pk, details={"uhid": membership.uhid})
            else:
                staff_role = requested_role
                is_active = True  # only Admin reaches here, after the invite-code check
                employee_id = str(data.get("employee_id") or data.get("staff_id") or "").strip()
                if not employee_id:
                    employee_id = f"EMP-{uuid.uuid4().hex[:10].upper()}"

                while StaffProfile.objects.filter(employee_id=employee_id).exists():
                    employee_id = f"EMP-{uuid.uuid4().hex[:10].upper()}"

                StaffProfile.objects.create(
                    user=user,
                    role=staff_role,
                    phone=normalized_phone[:15],
                    employee_id=employee_id,
                    license_number=str(
                        data.get("license_number") or data.get("nursing_registration") or ""
                    ).strip()[:100],
                    specialization=str(data.get("specialization") or "").strip()[:100],
                    department_name=str(data.get("department") or "").strip()[:100],
                    years_experience=str(data.get("experience") or "").strip()[:20],
                    is_active_staff=is_active,
                )

                message = "Admin account created. You can now sign in with your username and password."

                return Response(
                    {
                        "status": "success",
                        "pending_approval": not is_active,
                        "role": requested_role,
                        "message": message,
                        "user": {
                            "id": user.id,
                            "username": user.username,
                            "email": user.email,
                            "name": full_name,
                        },
                    },
                    status=status.HTTP_201_CREATED,
                )
    except Exception:
        logger.exception("Account registration failed")
        return Response(
            {"error": "Account registration failed."},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR,
        )

    email_status, email_message, email_delivery = send_email_otp(email, purpose="verify_email")
    verification = {
        "channel": "email",
        "sent": email_status == "pending" and email_delivery in ("email", "console"),
        "delivery": email_delivery,
        "message": email_message,
    }
    return Response(
        {
            "status": "success",
            "pending_approval": False,
            "role": "Patient",
            "message": "Patient account created. Verify your email before signing in.",
            "email_verified": False,
            "phone_verified": False,
            "verification": verification,
            "user": {
                "id": created_patient.user_id,
                "username": created_patient.user.username,
                "email": email,
                "name": full_name,
            },
            "patient": {
                "id": created_patient.id,
                "name": created_patient.name,
                "age": created_patient.age,
                "date_of_birth": str(created_patient.date_of_birth) if created_patient.date_of_birth else None,
                "gender": created_patient.gender,
                "phone": created_patient.phone,
                "email": email,
                "hospitals": _patient_hospitals_payload(created_patient),
            },
        },
        status=status.HTTP_201_CREATED,
    )


def _refuse_staff_on_patient_login(user):
    # Tokens for a user with a staff profile act as staff across the API, so
    # a staff member who also has a patient record must not skip the
    # password + SMS OTP path by signing in here.
    if user is not None and StaffProfile.objects.filter(user=user).exists():
        return Response(
            {"error": "Staff accounts must sign in with username, password and the SMS code."},
            status=status.HTTP_403_FORBIDDEN,
        )
    return None


def _otp_response(status_name, message, delivery=None):
    if status_name == "invalid":
        return Response({"error": message}, status=status.HTTP_400_BAD_REQUEST)
    if status_name == "limited":
        return Response({"error": message}, status=status.HTTP_429_TOO_MANY_REQUESTS)
    if status_name == "unavailable":
        return Response({"error": message, "delivery": delivery}, status=status.HTTP_503_SERVICE_UNAVAILABLE)
    body = {"status": "pending", "message": message}
    if delivery:
        body["delivery"] = delivery
    return Response(body)


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_otp_request(request):
    status_name, message, delivery = request_patient_otp(
        request.data.get("phone") or request.data.get("mobile")
    )
    return _otp_response(status_name, message, delivery)


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_otp_verify(request):
    patient, error = verify_patient_otp(
        request.data.get("phone") or request.data.get("mobile"),
        request.data.get("otp"),
    )
    if error or patient is None or patient.user is None:
        code = status.HTTP_401_UNAUTHORIZED
        if error == "Too many OTP requests. Please try again later.":
            code = status.HTTP_429_TOO_MANY_REQUESTS
        return Response({"error": error or "Invalid OTP."}, status=code)
    refused = _refuse_staff_on_patient_login(patient.user)
    if refused:
        return refused
    return Response({
        "status": "success",
        **_auth_response(patient.user, patient, request=request),
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_email_otp_request(request):
    status_name, message, delivery = send_email_otp(
        request.data.get("email"),
        purpose="verify_email",
    )
    return _otp_response(status_name, message, delivery)


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_email_otp_verify(request):
    patient, error = verify_email_otp(request.data.get("email"), request.data.get("otp"))
    if error or patient is None:
        code = status.HTTP_401_UNAUTHORIZED
        if error == "Too many OTP requests. Please try again later.":
            code = status.HTTP_429_TOO_MANY_REQUESTS
        return Response({"error": error or "Invalid OTP."}, status=code)
    return Response({
        "status": "success",
        "email_verified": True,
        "message": "Email verified. You can now sign in with your email and password.",
        "patient": {
            "id": patient.id,
            "email": patient.user.email if patient.user else "",
        },
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_email_login(request):
    # S-L1: a per-account lockout on top of the per-address rate limit, so
    # many addresses cannot keep guessing one patient's password.
    email = str(request.data.get("email") or "").strip().lower()
    lockout_keys = security.login_keys(
        f"patient-email:{email}",
        User.objects.filter(email__iexact=email).only("pk", "date_joined") if email else (),
    )
    if security.any_locked_out(lockout_keys):
        record_audit(request, "auth.patient_login.locked", details={"method": "email"})
        return Response({"error": LOCKED_OUT_MESSAGE}, status=status.HTTP_429_TOO_MANY_REQUESTS)
    patient, error, http_status = authenticate_patient_email(
        email,
        request.data.get("password") or "",
    )
    if patient is None:
        if http_status == status.HTTP_401_UNAUTHORIZED:
            security.record_failures(lockout_keys)
        return Response({"error": error}, status=http_status)
    security.clear_login_failures(f"patient-email:{email}", patient.user)
    refused = _refuse_staff_on_patient_login(patient.user)
    if refused:
        return refused
    return Response({
        "status": "success",
        **_auth_response(patient.user, patient, request=request),
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def patient_token_login(request):
    from .patient_auth import patients_for_identifier

    identifier = str(
        request.data.get("identifier") or request.data.get("token") or request.data.get("patient_id") or ""
    ).strip()
    # S-L1: one mobile number can match several family accounts; each of them
    # is charged for a wrong password, and any locked one stops the attempt.
    lockout_keys = security.login_keys(
        f"patient-id:{identifier}",
        [p.user for p in patients_for_identifier(identifier) if p.user_id],
    )
    if security.any_locked_out(lockout_keys):
        record_audit(request, "auth.patient_login.locked", details={"method": "identifier"})
        return Response({"error": LOCKED_OUT_MESSAGE}, status=status.HTTP_429_TOO_MANY_REQUESTS)
    patient = authenticate_patient_identifier(identifier, request.data.get("password") or "")
    if patient is None or patient.user is None:
        security.record_failures(lockout_keys)
        return Response(
            {"error": "Invalid patient credentials."},
            status=status.HTTP_401_UNAUTHORIZED,
        )
    security.clear_login_failures(f"patient-id:{identifier}", patient.user)
    refused = _refuse_staff_on_patient_login(patient.user)
    if refused:
        return refused
    return Response({
        "status": "success",
        **_auth_response(patient.user, patient, request=request),
    })


@api_view(["GET"])
@permission_classes([IsAuthenticated])
def patient_me(request):
    from .permissions import get_linked_patient
    from .proxy_access import get_proxy_grant, proxy_payload

    patient = get_linked_patient(request.user)
    if patient is None:
        return Response(
            {"error": "Not authorized as a patient."},
            status=status.HTTP_403_FORBIDDEN,
        )
    grant = get_proxy_grant(request.user)
    return Response({
        "role": "Patient",
        "patient": patient_payload(patient),
        # BUG-11: the UHID each hospital issued, so the app shows it rather
        # than the internal record id.
        "hospitals": _patient_hospitals_payload(patient),
        # Set when a family member is signed in with view-only access.
        "proxy": proxy_payload(grant) if grant else None,
        "user": {
            "id": request.user.id,
            "username": request.user.username,
            "email": request.user.email,
        },
    })


# ----------------------------------------------------------------------
# Staff password reset by one-time code: SMS (Twilio Verify) when it is
# configured and the account has a mobile number, otherwise by e-mail
# (users/staff_reset_email.py) unless STAFF_PASSWORD_RESET_EMAIL is off.
# ----------------------------------------------------------------------

_RESET_SENT = "If an active staff account matches, a code was sent to its registered mobile number or email address."
_RESET_UNAVAILABLE = "Password reset is not configured on this server. Contact your hospital administrator."


def _staff_user_for_reset(identifier):
    """(user, phone) for an active staff account; phone may be "" when none is on record."""
    identifier = str(identifier or "").strip()
    if not identifier:
        return None, None
    user = (
        User.objects.filter(username__iexact=identifier, is_active=True).first()
        or User.objects.filter(email__iexact=identifier, is_active=True).first()
    )
    staff_data = _get_staff_data(user) if user else None
    if staff_data is None:
        return None, None
    return user, normalize_phone(staff_data.get("phone"))


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_password_reset_request(request):
    """Send a reset code by SMS, or by e-mail without SMS. Never reveals whether the account exists."""
    user, phone = _staff_user_for_reset(request.data.get("username") or request.data.get("email"))
    verify_service = get_twilio_verify_service()
    sms_ready = verify_service.is_configured()
    if not sms_ready and not staff_reset_email.email_route_enabled():
        return Response({"error": _RESET_UNAVAILABLE}, status=status.HTTP_503_SERVICE_UNAVAILABLE)
    if user is not None:
        if sms_ready and phone:
            result = verify_service.start_verification(phone, channel="sms")
            if not result.ok:
                logger.warning("Password reset code could not be sent")
        elif staff_reset_email.email_route_enabled():
            staff_reset_email.send_reset_code(user)
        record_audit(request, "auth.password_reset.requested", user=user)
    return Response({"message": _RESET_SENT})


def _reset_code_ok(user, phone, code):
    """
    (ok, email_record). An e-mailed code when one is outstanding, otherwise
    the SMS code. An e-mailed code is spent only after the new password passes.
    """
    if staff_reset_email.has_live_code(user):
        record = staff_reset_email.match_reset_code(user, code)
        return record is not None, record
    verify_service = get_twilio_verify_service()
    ok = bool(phone) and verify_service.is_configured() and verify_service.check_verification(phone, code).ok
    return ok, None


@api_view(["POST"])
@permission_classes([AllowAny])
def staff_password_reset_confirm(request):
    """Check the code, set the new password and sign the account out everywhere."""
    from django.contrib.auth.password_validation import validate_password

    identifier = request.data.get("username") or request.data.get("email")
    code = "".join(ch for ch in str(request.data.get("code") or request.data.get("otp") or "") if ch.isdigit())
    new_password = request.data.get("new_password") or ""
    if not identifier or len(code) < 4 or not new_password:
        return Response(
            {"error": "Username, code and new password are required."},
            status=status.HTTP_400_BAD_REQUEST,
        )
    if security.is_locked_out(f"reset:{identifier}"):
        return Response({"error": "Too many attempts. Try again later."}, status=status.HTTP_429_TOO_MANY_REQUESTS)

    user, phone = _staff_user_for_reset(identifier)
    code_ok, email_record = _reset_code_ok(user, phone, code) if user is not None else (False, None)
    if not code_ok:
        security.record_failure(f"reset:{identifier}")
        return Response({"error": "The code is invalid or has expired."}, status=status.HTTP_400_BAD_REQUEST)

    try:
        validate_password(new_password, user=user)
    except ValidationError as exc:
        return Response({"error": " ".join(exc.messages)}, status=status.HTTP_400_BAD_REQUEST)
    if email_record is not None and not staff_reset_email.consume(email_record):
        return Response({"error": "The code is invalid or has expired."}, status=status.HTTP_400_BAD_REQUEST)

    user.set_password(new_password)
    user.save(update_fields=["password"])
    revoke_all_sessions(user, "password reset")
    # A new password ends any lockout of this account, whichever identifier it hit.
    security.clear_login_failures(identifier, user)
    security.clear_failures(f"reset:{identifier}")
    record_audit(request, "auth.password_reset.completed", user=user)
    return Response({"message": "Password updated. Sign in with your new password."})
