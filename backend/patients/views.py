from django.db import transaction
from django.db.models import Q
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework import status
from rest_framework.exceptions import NotFound, PermissionDenied

from .models import Patient, PatientDocument, PatientHospital
from .serializers import PatientSerializer, PatientHospitalSerializer
from .uhid import ensure_uhid, next_uhid
from audit.read_audit import audit_patient_read
from audit.services import record_audit
from users.care_scope import limit_to_patients_in_care
from users.viewsets import HospitalScopedViewSet
from users.permissions import (
    IsReceptionist,
    IsDoctor,
    IsNurse,
    IsAdmin,
    IsBillingStaffReadOnly,
    IsHospitalManager,
    IsHospitalManagerReadOnly,
    IsLabStaff,
    IsPharmacist,
    IsBloodBankStaff,
    IsBloodBankStaffReadOnly,
    IsPatientReadOnly,
    IsLinkedPatient,
    get_linked_patient,
    get_user_hospital_ids,
    is_active_staff,
    parse_hospital_id,
)


def _is_true(value):
    return str(value).lower() in ("1", "true", "yes", "on")


LOOKUP_MIN_CHARS = 3
LOOKUP_MAX_RESULTS = 20
VISIBLE_PHONE_DIGITS = 4


def _masked_phone(phone):
    phone = phone or ""
    if len(phone) <= VISIBLE_PHONE_DIGITS:
        return ""
    return "*" * (len(phone) - VISIBLE_PHONE_DIGITS) + phone[-VISIBLE_PHONE_DIGITS:]


class PatientViewSet(HospitalScopedViewSet):
    queryset = Patient.objects.select_related("hospital").prefetch_related("hospital_memberships", "allergies")
    serializer_class = PatientSerializer
    permission_classes = [
        IsReceptionist | IsDoctor | IsNurse | IsAdmin | IsPatientReadOnly | IsHospitalManagerReadOnly | IsBillingStaffReadOnly | IsBloodBankStaffReadOnly
    ]

    def get_permissions(self):
        action_name = getattr(self, "action", None)
        if action_name == "delete_document":
            # Clinical documents are evidence; only an administrator removes them.
            return [(IsAdmin | IsHospitalManager)()]
        if action_name == "documents":
            return [(IsReceptionist | IsDoctor | IsNurse | IsAdmin | IsLinkedPatient)()]
        if action_name == "allergy_status":
            return [(IsDoctor | IsNurse)()]
        if action_name in ("link", "portal_invite"):
            # Registering an existing patient here, or inviting them to the
            # portal: the front desk and administrators.
            return [(IsReceptionist | IsAdmin)()]
        if action_name == "lookup":
            # Finding a patient to order for; Lab Staff may not browse the list.
            # Pharmacists find the patient named on a paper prescription (F13).
            # Blood Bank Staff need patient search to create blood requests (F-08).
            return [(IsLabStaff | IsPharmacist | IsBloodBankStaff | IsReceptionist | IsDoctor | IsNurse | IsAdmin)()]
        if action_name == "timeline":
            # Clinical history: clinicians, and the patient for their own record.
            return [(IsDoctor | IsNurse | IsAdmin | IsLinkedPatient)()]
        return super().get_permissions()

    def _document_payload(self, document):
        # Files are private; they are fetched through the audited documents API.
        file_url = None
        if document.file:
            file_url = self.request.build_absolute_uri(f"/api/documents/{document.id}/download/")
        return {
            "id": document.id,
            "patient": document.patient_id,
            "title": document.title,
            "folder": document.folder,
            "file": file_url,
            "uploaded_at": document.uploaded_at,
        }

    @action(
        detail=True,
        methods=["get", "post"],
        url_path="documents",
        parser_classes=[MultiPartParser, FormParser, JSONParser],
    )
    def documents(self, request, pk=None):
        patient = self.get_object()
        if request.method == "GET":
            rows = self._document_scope(patient).order_by("-uploaded_at")
            return Response([self._document_payload(row) for row in rows])

        upload = request.FILES.get("file")
        if upload is None:
            return Response(
                {"error": "A file is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        from documents.views import validate_file_upload

        is_valid, error = validate_file_upload(upload)
        if not is_valid:
            return Response({"error": error}, status=status.HTTP_400_BAD_REQUEST)
        hospital_id = self.get_object_hospital_id(patient)
        if hospital_id is None:
            raise PermissionDenied("Select the hospital this document belongs to.")
        document = PatientDocument.objects.create(
            patient=patient,
            hospital_id=hospital_id,
            title=(request.data.get("title") or upload.name)[:150],
            folder=(request.data.get("folder") or "")[:100],
            file=upload,
        )
        record_audit(request, "documents.document.upload", document, hospital=hospital_id)
        return Response(self._document_payload(document), status=status.HTTP_201_CREATED)

    @action(detail=False, methods=["get"])
    def lookup(self, request):
        """Find a patient to place an order for (walk-in lab orders).

        For staff who may not browse the patient list: needs at least three
        characters of a name, phone or UHID, returns at most 20 matches with
        only what tells patients apart, and every lookup is audited.
        """
        search = (request.query_params.get("search") or "").strip()
        if len(search) < LOOKUP_MIN_CHARS:
            return Response(
                {"error": f"Type at least {LOOKUP_MIN_CHARS} characters of a name, phone or UHID."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        acting = set(self.get_acting_hospital_ids())
        uhid_match = Patient.objects.filter(
            hospital_memberships__hospital_id__in=acting,
            hospital_memberships__uhid__icontains=search,
        ).values("pk")
        patients = list(
            self.get_queryset()
            .filter(Q(name__icontains=search) | Q(phone__icontains=search) | Q(pk__in=uhid_match))
            .prefetch_related("hospital_memberships")
            .order_by("name", "pk")[:LOOKUP_MAX_RESULTS]
        )
        audit_patient_read(self, "lookup", [patient.pk for patient in patients])
        return Response([
            {
                "id": patient.pk,
                "name": patient.name,
                "age": patient.age,
                "gender": patient.gender,
                "phone": _masked_phone(patient.phone),
                # RL-03: the acting hospital's UHID tells same-name patients apart.
                "uhid": next((m.uhid for m in patient.hospital_memberships.all()
                              if m.hospital_id in acting and m.is_active and m.uhid), ""),
            }
            for patient in patients
        ])

    @action(detail=True, methods=["get"])
    def timeline(self, request, pk=None):
        """Longitudinal record (B9, D12) at the acting hospitals; every read is audited."""
        from .timeline import build_timeline

        patient = self.get_object()
        for_patient = bool(get_linked_patient(request.user)) and not is_active_staff(request.user)
        if for_patient:
            hospital_ids = set(patient.hospital_memberships.filter(is_active=True).values_list("hospital_id", flat=True))
            if patient.hospital_id:
                hospital_ids.add(patient.hospital_id)
        else:
            hospital_ids = self.get_acting_hospital_ids()
        events = build_timeline(patient, hospital_ids, for_patient=for_patient)
        record_audit(request, "patients.timeline.read", patient,
                     hospital=self.get_object_hospital_id(patient), details={"events": len(events)})
        return Response({"patient": patient.pk, "patient_name": patient.name, "events": events})

    @action(detail=False, methods=["delete"], url_path=r"documents/(?P<doc_id>[0-9]+)")
    def delete_document(self, request, doc_id=None):
        try:
            document = PatientDocument.objects.select_related("patient").get(pk=doc_id)
        except PatientDocument.DoesNotExist:
            raise NotFound("Document not found.")
        patient = self.get_queryset().filter(pk=document.patient_id).first()
        if patient is None or not self._document_scope(patient).filter(pk=document.pk).exists():
            raise NotFound("Document not found.")
        record_audit(request, "documents.document.delete", document, hospital=document.hospital_id)
        document.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)

    def destroy(self, request, *args, **kwargs):
        patient = self.get_object()
        own_hospital = self.get_object_hospital_id(patient)
        if self._used_by_other_hospital(patient, own_hospital):
            # Visits, prescriptions, lab results and invoices cascade from
            # Patient, so deleting here would erase another hospital's records.
            return Response(
                {"error": "This patient is registered or has records at another hospital and cannot be deleted."},
                status=status.HTTP_409_CONFLICT,
            )
        self.perform_destroy(patient)
        return Response(status=status.HTTP_204_NO_CONTENT)

    def _used_by_other_hospital(self, patient, own_hospital):
        from users.viewsets import resolve_hospital_lookup

        if patient.hospital_id not in (None, own_hospital):
            return True
        for relation in patient._meta.related_objects:
            if not relation.one_to_many and not relation.one_to_one:
                continue
            lookup = resolve_hospital_lookup(relation.related_model)
            if not lookup:
                continue
            rows = relation.related_model._default_manager.filter(**{relation.field.name: patient})
            if rows.exclude(**{lookup: own_hospital}).exclude(**{f"{lookup}__isnull": True}).exists():
                return True
        return False

    def _document_scope(self, patient):
        """Documents of this patient that belong to the acting hospitals."""
        rows = patient.documents.all()
        if get_linked_patient(self.request.user) and not is_active_staff(self.request.user):
            from .models import released_to_patient

            return released_to_patient(rows)
        return rows.filter(hospital_id__in=self.get_acting_hospital_ids())

    def get_object_hospital_id(self, obj):
        hospital_ids = self.get_acting_hospital_ids()
        if obj.hospital_id in hospital_ids:
            return obj.hospital_id
        return (
            obj.hospital_memberships.filter(is_active=True, hospital_id__in=hospital_ids)
            .values_list("hospital_id", flat=True)
            .first()
        )

    def get_queryset(self):
        queryset = self._base_queryset()
        linked_patient = get_linked_patient(self.request.user)
        if linked_patient and not is_active_staff(self.request.user):
            return queryset.filter(pk=linked_patient.pk)

        # A patient is a shared identity: visible to a hospital that
        # registered them directly or holds an active membership for them.
        hospital_ids = self.get_acting_hospital_ids()
        if not hospital_ids:
            return queryset.none()
        def in_hospitals(ids):
            ids = list(ids)
            return Q(hospital_id__in=ids) | Q(
                hospital_memberships__hospital_id__in=ids,
                hospital_memberships__is_active=True,
            )

        queryset = queryset.filter(in_hospitals(hospital_ids))
        # A Doctor sees only the patients in their own care.
        queryset = limit_to_patients_in_care(
            queryset, self.request.user, hospital_ids, in_hospitals
        ).distinct()

        # Search filter
        search = (self.request.query_params.get("search") or "").strip()
        # lookup() applies its own, narrower search.
        if search and self.action != "lookup":
            # UHIDs are issued per hospital: match only the acting hospitals'.
            uhid_match = Patient.objects.filter(
                hospital_memberships__hospital_id__in=hospital_ids,
                hospital_memberships__uhid__icontains=search,
            ).values("pk")
            queryset = queryset.filter(
                Q(name__icontains=search)
                | Q(phone__icontains=search)
                | Q(condition__icontains=search)
                | Q(pk__in=uhid_match)
            )

        # Status filter
        status_filter = self.request.query_params.get("status")
        if status_filter:
            queryset = queryset.filter(status=status_filter)

        return queryset

    def create(self, request, *args, **kwargs):
        # Validate hospital access
        hospital_id = parse_hospital_id(request.data.get("hospital"))
        if hospital_id:
            user_hospital_ids = get_user_hospital_ids(request.user)
            if hospital_id not in user_hospital_ids:
                raise PermissionDenied("You do not have access to this hospital.")
        
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        duplicates = self._possible_duplicates(serializer.validated_data)
        confirmed = _is_true(request.data.get("confirm_new"))
        if not duplicates and not confirmed and self._portal_account_elsewhere(serializer.validated_data):
            # BUG-01: the person already has a patient-app account, so link that
            # record here instead of making a second one.
            return Response(
                {
                    "error": "This mobile number already has a patient app account. Link the existing "
                             "patient with their date of birth, or confirm this is a different person.",
                    "portal_account": True,
                },
                status=status.HTTP_409_CONFLICT,
            )
        if duplicates and not confirmed:
            return Response(
                {
                    "error": "A patient with this mobile number is already registered here. "
                             "Use the existing record, or confirm this is a different person.",
                    "duplicates": [
                        {"id": p.id, "name": p.name, "age": p.age, "gender": p.gender, "phone": p.phone}
                        for p in duplicates
                    ],
                },
                status=status.HTTP_409_CONFLICT,
            )
        self.perform_create(serializer)

        return Response(
            serializer.data,
            status=status.HTTP_201_CREATED
        )

    @transaction.atomic
    def perform_create(self, serializer):
        # F1: registration and the UHID succeed or fail together.
        super().perform_create(serializer)
        patient = serializer.instance
        if patient.hospital_id:
            membership, _ = ensure_uhid(patient, patient.hospital)
            record_audit(self.request, "patients.uhid.issue", patient, hospital=patient.hospital_id,
                         details={"uhid": membership.uhid})

    @action(detail=True, methods=["post"], url_path="allergy-status")
    def allergy_status(self, request, pk=None):
        """
        POST /api/patients/{id}/allergy-status/ {"status": "No known allergies" | "Unknown"}.

        Records that the patient was asked and has no known allergies (or
        that it is not known). "No known allergies" is refused while an
        allergy is on record; allergies are added at clinical/allergies/.
        """
        from rest_framework.exceptions import ValidationError

        patient = self.get_object()
        wanted = str(request.data.get("status") or "").strip()
        if wanted not in ("No known allergies", "Unknown"):
            raise ValidationError({"status": "Choose No known allergies or Unknown."})
        if wanted == "No known allergies" and patient.allergies.exists():
            return Response(
                {"error": "This patient has an allergy on record. Mark it entered in error first.",
                 "allergy_on_record": True},
                status=status.HTTP_409_CONFLICT,
            )
        patient.allergy_status = wanted
        patient.save(update_fields=["allergy_status"])
        record_audit(request, "patients.allergy_status.set", patient,
                     hospital=self.get_object_hospital_id(patient), details={"status": wanted})
        return Response({"allergy_status": patient.effective_allergy_status})

    @action(detail=True, methods=["post"], url_path="portal-invite")
    def portal_invite(self, request, pk=None):
        """
        POST /api/patients/{id}/portal-invite/ {"email": "..."}: e-mail a
        desk-registered patient a link to set a portal password (users/portal_invite.py).
        """
        from hospital.models import Hospital
        from users.portal_invite import send_portal_invite

        patient = self.get_object()
        hospital = Hospital.objects.get(pk=self.get_object_hospital_id(patient))
        return send_portal_invite(request, patient, hospital)

    @staticmethod
    def _portal_account_elsewhere(data):
        """A patient-app account with this mobile number (not visible at the acting hospital)."""
        digits = "".join(ch for ch in str(data.get("phone") or "") if ch.isdigit())[-10:]
        if len(digits) < 10:
            return False
        return Patient.objects.filter(phone__endswith=digits, user__isnull=False).exists()

    @action(detail=False, methods=["post"])
    def link(self, request):
        """
        POST /api/patients/link/ {"phone", "date_of_birth"} — register an existing
        patient (for example a patient-app account) at the acting hospital (BUG-01).

        The desk must give both the mobile number and the date of birth, so
        nobody can be found by a number alone. Issues the hospital's UHID once;
        repeating it returns the same registration. Every link is audited.
        """
        from config.hospital_time import hospital_today
        from patients.self_registration import parse_date_of_birth
        from rest_framework.exceptions import ValidationError
        from users.permissions import get_request_hospital_id, hospitals_with_role

        hospital_id = get_request_hospital_id(request, self)
        if hospital_id is None or not hospitals_with_role(request.user, [hospital_id], ["Receptionist", "Admin"]):
            raise PermissionDenied("Choose a hospital where you work at the front desk.")
        digits = "".join(ch for ch in str(request.data.get("phone") or "") if ch.isdigit())[-10:]
        if len(digits) < 10:
            raise ValidationError({"phone": "Enter the 10-digit mobile number."})
        dob = parse_date_of_birth(request.data.get("date_of_birth"), hospital_today())
        matches = list(Patient.objects.filter(phone__endswith=digits, date_of_birth=dob)[:2])
        if not matches:
            return Response(
                {"error": "No patient has this mobile number and date of birth. Register them as new.",
                 "not_found": True},
                status=status.HTTP_404_NOT_FOUND,
            )
        if len(matches) > 1:
            return Response(
                {"error": "More than one patient has this mobile number and date of birth. "
                          "Ask the patient to join the hospital from the patient app.",
                 "multiple": True},
                status=status.HTTP_409_CONFLICT,
            )
        patient = matches[0]
        from hospital.models import Hospital
        membership, created = ensure_uhid(patient, Hospital.objects.get(pk=hospital_id))
        record_audit(request, "patients.link" if created else "patients.link.repeat", patient,
                     hospital=hospital_id, details={"uhid": membership.uhid})
        # ``created`` lets a screen tell "registered now" from "already here"
        # (the status code says the same; clients reading only the body need it).
        data = {**self.get_serializer(patient).data, "created": created}
        return Response(data, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)

    def _possible_duplicates(self, data, limit=5):
        """Patients at the acting hospitals with the same mobile number (B5)."""
        phone = data.get("phone")
        if not phone:
            return []
        hospital_ids = self.get_acting_hospital_ids()
        hospital = data.get("hospital")
        if hospital is not None:
            hospital_ids = [h for h in hospital_ids if h == hospital.pk]
        if not hospital_ids:
            return []
        rows = Patient.objects.filter(phone=phone).filter(
            Q(hospital_id__in=hospital_ids)
            | Q(hospital_memberships__hospital_id__in=hospital_ids, hospital_memberships__is_active=True)
        ).distinct().order_by("-created_at")
        return list(rows[:limit])

    def update(self, request, *args, **kwargs):
        partial = kwargs.pop("partial", False)
        instance = self.get_object()

        serializer = self.get_serializer(
            instance,
            data=request.data,
            partial=partial
        )

        serializer.is_valid(raise_exception=True)
        self.perform_update(serializer)

        return Response(serializer.data)


class PatientHospitalViewSet(HospitalScopedViewSet):
    queryset = PatientHospital.objects.all()
    serializer_class = PatientHospitalSerializer
    permission_classes = [IsReceptionist | IsAdmin]

    def get_queryset(self):
        queryset = super().get_queryset()

        hospital_id = self.request.query_params.get("hospital")
        if hospital_id:
            queryset = queryset.filter(hospital_id=hospital_id)

        return queryset

    @transaction.atomic
    def perform_create(self, serializer):
        # F1: a blank UHID means "issue the next one" for that hospital.
        extra = self._check_tenancy(serializer.validated_data)
        hospital = serializer.validated_data.get("hospital") or extra.get("hospital")
        if not serializer.validated_data.get("uhid") and hospital is not None:
            extra["uhid"] = next_uhid(hospital)
        instance = serializer.save(**extra)
        self._audit("create", instance)