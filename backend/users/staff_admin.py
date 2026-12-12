"""
Hospital staff administration: list the acting hospital's staff and change or
end a membership. Staff join only by this hospital's invitation
(staff_invite.py); there is no open list of applicants. Only that hospital's
Admin or Hospital Manager may do this, and only an Admin may grant the Admin
role. Every change is audited.
"""

from django.contrib.auth import get_user_model
from django.db import transaction
from django.db.models import Q
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from audit.services import record_audit
from hospital.models import Department

from . import security
from .tokens import revoke_all_sessions
from .models import StaffHospitalMembership, StaffRole
from .permissions import (
    get_request_hospital_id,
    get_user_hospital_ids,
    get_user_roles,
    is_active_staff,
)

User = get_user_model()
MANAGER_ROLES = {StaffRole.ADMIN, StaffRole.HOSPITAL_MANAGER}


def department_in_hospital(value, hospital_id):
    """
    The hospital's Department for an id sent by a client, or None when no
    department was given. Anything that is not the id of one of this
    hospital's departments (a name, a fraction, a list...) is a field error,
    never a server error.
    """
    if value in (None, ""):
        return None
    text = str(value).strip() if isinstance(value, (int, str)) and not isinstance(value, bool) else ""
    department = (
        Department.objects.filter(pk=int(text), hospital_id=hospital_id).first() if text.isdigit() else None
    )
    if department is None:
        raise ValidationError({"department": "Choose a department of this hospital from the list."})
    return department

def _acting_hospital(request):
    """The single hospital being administered; the caller must manage it."""
    if not is_active_staff(request.user):
        raise PermissionDenied("Staff only.")
    allowed = get_user_hospital_ids(request.user)
    hospital_id = get_request_hospital_id(request)
    if hospital_id is None and len(allowed) == 1:
        hospital_id = allowed[0]
    if hospital_id is None:
        raise ValidationError({"hospital": "Select the hospital to administer."})
    if hospital_id not in allowed:
        raise PermissionDenied("You are not a member of that hospital.")
    roles = set(get_user_roles(request.user, hospital_id))
    if not roles & MANAGER_ROLES:
        raise PermissionDenied("Only this hospital's Admin or Manager can manage staff.")
    return hospital_id, roles


def _role(value, granter_roles):
    if value not in StaffRole.values:
        raise ValidationError({"role": f"Role must be one of: {', '.join(StaffRole.values)}."})
    if value == StaffRole.ADMIN and StaffRole.ADMIN not in granter_roles:
        raise PermissionDenied("Only an Admin can grant the Admin role.")
    # Decision 1 / Q1 (2026-11-09): a Manager hands out clinical and
    # operational roles, never Admin or another Hospital Manager.
    if value == StaffRole.HOSPITAL_MANAGER and StaffRole.ADMIN not in granter_roles:
        raise PermissionDenied("Only an Admin can grant the Hospital Manager role.")
    return value


def _row(profile, membership=None):
    user = profile.user
    return {
        "id": user.id,
        "username": user.username,
        "name": user.get_full_name() or user.username,
        "email": user.email,
        "phone": profile.phone,
        "employee_id": profile.employee_id,
        "requested_role": profile.role,
        "is_active_staff": profile.is_active_staff,
        # Invited but has not opened the link and set a password yet.
        "invite_pending": not user.has_usable_password(),
        "membership": None if membership is None else {
            "hospital": membership.hospital_id,
            "role": membership.role,
            "department": membership.department_id,
            "is_active": membership.is_active,
        },
    }


class StaffListView(APIView):
    """GET /api/users/ — staff of the acting hospital."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        hospital_id, _ = _acting_hospital(request)
        memberships = StaffHospitalMembership.objects.filter(hospital_id=hospital_id).select_related(
            "staff__user"
        )
        search = (request.query_params.get("search") or "").strip()
        if search:
            memberships = memberships.filter(
                Q(staff__user__username__icontains=search) | Q(staff__user__first_name__icontains=search)
                | Q(staff__user__last_name__icontains=search) | Q(staff__employee_id__icontains=search)
            )
        staff = [_row(m.staff, m) for m in memberships.order_by("staff__user__username")[:500]]
        return Response({"staff": staff})


class StaffMembershipView(APIView):
    """PATCH /api/users/<id>/membership/ {role?, is_active?, department?} in the acting hospital."""

    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def patch(self, request, user_id):
        hospital_id, granter_roles = _acting_hospital(request)
        try:
            membership = StaffHospitalMembership.objects.select_for_update().select_related("staff__user").get(
                staff__user_id=user_id, hospital_id=hospital_id
            )
        except StaffHospitalMembership.DoesNotExist:
            raise NotFound("This person is not staff at this hospital.")
        if membership.staff.user_id == request.user.id:
            raise ValidationError("You cannot change your own access.")
        if membership.role == StaffRole.ADMIN and StaffRole.ADMIN not in granter_roles:
            raise PermissionDenied("Only an Admin can change another Admin.")
        if membership.role == StaffRole.HOSPITAL_MANAGER and StaffRole.ADMIN not in granter_roles:
            raise PermissionDenied("Only an Admin can change a Hospital Manager.")
        changes = {}
        if "role" in request.data:
            membership.role = _role(request.data["role"], granter_roles)
            changes["role"] = membership.role
        if "is_active" in request.data:
            membership.is_active = str(request.data["is_active"]).lower() in ("true", "1", "yes")
            changes["is_active"] = membership.is_active
        if "department" in request.data:
            membership.department = department_in_hospital(request.data["department"], hospital_id)
            changes["department"] = membership.department_id
        if not changes:
            raise ValidationError("Nothing to change.")
        membership.save()
        if changes.get("is_active") is False and not StaffHospitalMembership.objects.filter(
            staff=membership.staff, is_active=True
        ).exists():
            # No hospital left: sign the person out everywhere now, not when tokens expire.
            revoke_all_sessions(membership.staff.user, "last hospital membership removed")
        record_audit(request, "users.staff.membership_changed", membership.staff, hospital=hospital_id,
                     details={"user": user_id, **changes})
        return Response(_row(membership.staff, membership))


class StaffSignInLockView(APIView):
    """
    GET    /api/users/<id>/sign-in-lock/ -> {locked, seconds_left}
    DELETE /api/users/<id>/sign-in-lock/ -> {was_locked}

    Only an Admin of the acting hospital, and only for that hospital's staff.
    A Hospital Manager cannot end a lock: unlocking bypasses a brute-force
    safeguard, so it stays with the Admin. Every unlock is audited.
    """

    permission_classes = [IsAuthenticated]

    def _target(self, request, user_id):
        hospital_id, roles = _acting_hospital(request)
        if StaffRole.ADMIN not in roles:
            raise PermissionDenied("Only this hospital's Admin can see or end a sign-in lock.")
        membership = (
            StaffHospitalMembership.objects.select_related("staff__user")
            .filter(staff__user_id=user_id, hospital_id=hospital_id).first()
        )
        if membership is None:
            raise NotFound("This person is not staff at this hospital.")
        return hospital_id, membership.staff

    def get(self, request, user_id):
        _, profile = self._target(request, user_id)
        keys = security.account_lock_keys(profile.user)
        locked = security.any_locked_out(keys)
        return Response({"locked": locked, "seconds_left": security.lock_seconds_left(keys) if locked else 0})

    def delete(self, request, user_id):
        hospital_id, profile = self._target(request, user_id)
        was_locked = security.clear_account_lock(profile.user)
        record_audit(request, "auth.staff_login.unlocked", profile, hospital=hospital_id,
                     details={"staff_user_id": profile.user_id, "was_locked": was_locked})
        return Response({"was_locked": was_locked})
