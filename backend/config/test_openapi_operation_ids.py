"""
Every operation in the OpenAPI schema needs its own operationId. When two
operations would share one, drf-spectacular renames the later ones with a
numeral suffix ("users_invite_create_2"), so generated clients get names that
depend on route order. These tests fail on any new collision.
"""
import re
from collections import Counter

from django.test import SimpleTestCase
from drf_spectacular.generators import SchemaGenerator

# Collisions that existed before this test was written (2026-12-02). Fix them
# one by one and remove them from this list; never add to it.
KNOWN_COLLISIONS = {
    "consent_forms_retrieve",
    "consent_records_retrieve",
    "documents_categories_retrieve",
    "documents_retrieve",
    "fhir_metadata_retrieve",
    "fhir_retrieve",
    "laboratory_imaging_images_retrieve",
}

SUFFIXED = re.compile(r"^(?P<base>.+)_(?P<n>\d+)$")


def _operations():
    schema = SchemaGenerator().get_schema(request=None, public=True)
    for path, item in schema["paths"].items():
        for method, operation in item.items():
            if isinstance(operation, dict) and "operationId" in operation:
                yield path, method, operation["operationId"]


class OperationIdTests(SimpleTestCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.operations = list(_operations())
        cls.ids = [op_id for _, _, op_id in cls.operations]

    def test_operation_ids_are_unique(self):
        duplicates = [op_id for op_id, n in Counter(self.ids).items() if n > 1]
        self.assertEqual(duplicates, [])

    def test_no_new_collision_was_renamed_with_a_numeral_suffix(self):
        ids = set(self.ids)
        collided = set()
        for op_id in ids:
            match = SUFFIXED.match(op_id)
            if match and match["base"] in ids:
                collided.add(match["base"])
        self.assertEqual(sorted(collided - KNOWN_COLLISIONS), [])

    def test_staff_invite_operations_have_their_own_names(self):
        by_route = {(path, method): op_id for path, method, op_id in self.operations}
        self.assertEqual(by_route[("/api/v1/users/invite/", "post")], "users_invite_staff")
        self.assertEqual(by_route[("/api/v1/users/{user_id}/invite/", "post")], "users_resend_staff_invite")
