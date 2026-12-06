"""
Settings for the browser (Playwright) end-to-end tests.

A throwaway SQLite file (E2E_DB_PATH) holds the seed_demo hospital. Every
outside service is off, staff sign in with the password alone, and the
throttles are loose enough for many sign-ins in one run. Never use this for
a real server.
"""

import os
from datetime import time

# development.py refuses to start without these; the e2e server needs no real ones.
os.environ.setdefault("DJANGO_SECRET_KEY", "e2e-only-not-a-secret")
os.environ.setdefault("GOOGLE_CLIENT_ID", "e2e-google-client")
# The fresh-hospital journey signs a new Admin up; e2e/final-validation.spec.js uses the same code.
os.environ.setdefault("ADMIN_INVITE_CODE", "e2e-admin-invite")

from .development import *  # noqa: E402,F403,F401

DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.sqlite3",
        "NAME": os.environ.get("E2E_DB_PATH", str(BASE_DIR / "e2e.sqlite3")),  # noqa: F405
        # The threaded dev server answers several browser requests at once. A
        # deferred transaction that turns into a write while another request
        # writes fails at once with "database is locked"; taking the write lock
        # up front makes it wait (up to the timeout) instead.
        "OPTIONS": {"transaction_mode": "IMMEDIATE", "timeout": 20},
    }
}

# No SMS, e-mail, Google or dev-login shortcuts: the tests use the real password form.
OTP_PROVIDER = "console"
PATIENT_OTP_DELIVERY = "console"
SMS_PROVIDER = "console"
STAFF_LOGIN_REQUIRE_OTP = False
TWILIO_ACCOUNT_SID = TWILIO_API_KEY = TWILIO_API_SECRET = ""
TWILIO_VERIFY_SERVICE_SID = TWILIO_AUTH_TOKEN = TWILIO_PHONE_NUMBER = ""
EMAIL_BACKEND = "django.core.mail.backends.locmem.EmailBackend"
DEV_LOGIN_ENABLED = False
AI_SCRIBE_ENABLED = False
FHIR_ENABLED = HL7_ENABLED = ABDM_ENABLED = False
CELERY_TASK_ALWAYS_EAGER = True

# Booking slots all day (a real hospital keeps 09:00-17:00): the fresh-hospital
# journey books, checks in and treats a patient "today" whenever CI runs. Only
# the last quarter hour of the hospital's day has no slot left.
APPOINTMENT_DAY_START = time(0, 0)
APPOINTMENT_DAY_END = time(23, 59)

RATE_LIMIT_ENABLED = False
REST_FRAMEWORK["DEFAULT_THROTTLE_CLASSES"] = []  # noqa: F405

PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]

# development.py logs every SQL query; keep the test output readable.
LOGGING["handlers"]["console"]["level"] = "WARNING"  # noqa: F405
LOGGING["root"]["level"] = "WARNING"  # noqa: F405
for _logger in LOGGING["loggers"].values():  # noqa: F405
    _logger["level"] = "WARNING"

# Console-mode OTP codes are random and live in this server's memory. The browser
# tests read them back from this file (e2e/helpers.js readOtp). E2E only.
E2E_OTP_LOG = os.environ.get("E2E_OTP_LOG")
if E2E_OTP_LOG:
    LOGGING["handlers"]["e2e_otp"] = {  # noqa: F405
        "class": "logging.FileHandler",
        "filename": E2E_OTP_LOG,
        "formatter": "simple",
        "level": "WARNING",
    }
    LOGGING["loggers"]["users.sms"] = {  # noqa: F405
        "handlers": ["console", "e2e_otp"],
        "level": "WARNING",
        "propagate": False,
    }
