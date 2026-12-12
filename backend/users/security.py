"""Staff sign-in safeguards: failed-attempt lockout and signed OTP challenges."""

import hashlib
import math
import time

from django.conf import settings
from django.core import signing
from django.core.cache import cache

# Single-key counters (one-time codes, reset codes, development sign-in):
# a fixed lock once the threshold is reached.
LOCKOUT_THRESHOLD = 5          # failed attempts before the key locks
LOCKOUT_SECONDS = 15 * 60      # how long the lock (and the failure count) lasts

# Password sign-in (staff and patient): progressive lockout. The first
# FREE_FAILURES wrong passwords are answered normally; the one that reaches
# FREE_FAILURES starts a 1 minute wait, and each failure after a wait ends
# starts a longer one, up to 15 minutes. Never permanent: a permanent lock
# would let anyone who knows a username keep that person out. Idea from
# Keycloak's DefaultBruteForceProtector (Apache-2.0), re-implemented here.
FREE_FAILURES = 5
LOCKOUT_WAITS = (60, 120, 240, 480, 900)   # 1, 2, 4, 8, then 15 minutes (cap)
FAILURE_MEMORY_SECONDS = 12 * 60 * 60      # a count is forgotten 12 h after the last failure


def _now():
    """Seconds since the epoch; a function so tests can move the clock."""
    return time.time()
CHALLENGE_SALT = "hms.staff-otp-challenge"
CHALLENGE_MAX_AGE = 10 * 60    # seconds a password-verified challenge stays valid


def _key(identifier):
    return f"staff-login-failures:{str(identifier or '').strip().lower()}"


def _account_key(user):
    # A separate namespace from typed identifiers, so no identifier a client
    # sends can collide with (and lock or clear) an account's counter. The
    # join time makes the key unique to this account even if an id is ever
    # reused (a database restored from backup, or test rollbacks).
    joined = int(user.date_joined.timestamp() * 1_000_000) if user.date_joined else 0
    return f"login-failures-account:{int(user.pk)}:{joined}"


def _locked(cache_key):
    return cache.get(cache_key, 0) >= LOCKOUT_THRESHOLD


def _incr(cache_key):
    try:
        cache.add(cache_key, 0, LOCKOUT_SECONDS)
        cache.incr(cache_key)
    except ValueError:  # key expired between add and incr
        cache.set(cache_key, 1, LOCKOUT_SECONDS)


def is_locked_out(identifier):
    return _locked(_key(identifier))


def record_failure(identifier):
    _incr(_key(identifier))


def clear_failures(identifier):
    cache.delete(_key(identifier))


# ---------------------------------------------------------------------------
# Per-account lockout (S-L1, S-L2)
#
# The counters above are keyed by what the client typed, so "dr.rao" and
# "rao@example.org" (the same account) had separate budgets. Password sign-in
# now also counts failures against every account the identifier resolves to.
# Staff and patient sign-in share the account counter, since both test the
# same password. The typed-identifier counter stays, so an identifier that
# matches no account locks exactly like one that does: the 429 does not reveal
# whether an account exists.
# ---------------------------------------------------------------------------

MAX_ACCOUNTS_PER_IDENTIFIER = 10   # bound the lookup; real identifiers match 1-3


def _login_key(identifier):
    # Its own namespace: before 2026-12-02 a typed identifier shared
    # "staff-login-failures:" with the reset-code and OTP counters, so typing
    # "reset:<name>" as a username counted against <name>'s reset codes.
    return f"login-failures-id:{str(identifier or '').strip().lower()}"


def login_keys(identifier, users=()):
    """Cache keys for one password attempt: the typed identifier plus each account."""
    keys = [_login_key(identifier)]
    keys.extend(_account_key(user) for user in list(users)[:MAX_ACCOUNTS_PER_IDENTIFIER])
    return keys


def staff_login_keys(identifier):
    from django.contrib.auth import get_user_model
    from django.db.models import Q

    ident = str(identifier or "").strip()
    if not ident:
        return login_keys(ident)
    users = (
        get_user_model().objects.filter(Q(username__iexact=ident) | Q(email__iexact=ident))
        .order_by("pk").only("pk", "date_joined")[:MAX_ACCOUNTS_PER_IDENTIFIER]
    )
    return login_keys(ident, users)


def lockout_wait_seconds(failures):
    """How long the failure numbered ``failures`` locks sign-in (0: no lock)."""
    if failures < FREE_FAILURES:
        return 0
    return LOCKOUT_WAITS[min(failures - FREE_FAILURES, len(LOCKOUT_WAITS) - 1)]


def locked_out_message(seconds_left):
    """The reply while locked. Keeps "Too many failed sign-in attempts": the
    mobile app recognises the lockout by that phrase."""
    minutes = max(1, math.ceil(seconds_left / 60))
    unit = "minute" if minutes == 1 else "minutes"
    return f"Too many failed sign-in attempts. Try again in {minutes} {unit} or reset your password."


def _until_key(key):
    return f"{key}:locked-until"


def _last_key(key):
    return f"{key}:last-failure"


def lock_seconds_left(keys):
    """Whole seconds until every key's lock has ended (0 when none is locked)."""
    now = _now()
    untils = cache.get_many([_until_key(key) for key in keys]).values()
    left = max((until - now for until in untils if until), default=0)
    return max(0, math.ceil(left))


def any_locked_out(keys):
    return lock_seconds_left(keys) > 0


def _count_failure(key, now):
    """Add one failure to ``key`` and return the new count."""
    last = cache.get(_last_key(key))
    if last is None or now - last > FAILURE_MEMORY_SECONDS:
        cache.set(key, 0, FAILURE_MEMORY_SECONDS)
    try:
        cache.add(key, 0, FAILURE_MEMORY_SECONDS)
        count = cache.incr(key)
    except ValueError:  # expired between add and incr
        cache.set(key, 1, FAILURE_MEMORY_SECONDS)
        count = 1
    cache.touch(key, FAILURE_MEMORY_SECONDS)
    cache.set(_last_key(key), now, FAILURE_MEMORY_SECONDS)
    return count


def record_failures(keys):
    """
    Count one wrong password against every key. Returns the wait in seconds
    of the longest lock this failure started (0 when it started none), so the
    caller can audit the start of a lockout once.
    """
    now = _now()
    started = 0
    for key in keys:
        wait = lockout_wait_seconds(_count_failure(key, now))
        if wait:
            # The cache entry outlives the wait a little; the stored time decides.
            cache.set(_until_key(key), now + wait, wait + 60)
            started = max(started, wait)
    return started


def _forget(keys):
    cache.delete_many([part for key in keys for part in (key, _last_key(key), _until_key(key))])


def clear_login_failures(identifier, user):
    """After a correct password: clear the typed identifier and that account only."""
    keys = [_login_key(identifier)]
    if user is not None:
        keys.append(_account_key(user))
    _forget(keys)


def _account_unlock_keys(user):
    """The account counter plus the identifiers its owner signs in with."""
    keys = [_account_key(user), _login_key(user.username)]
    if user.email:
        keys += [_login_key(user.email), _login_key(f"patient-email:{user.email.strip().lower()}")]
    return keys


def account_lock_seconds_left(user):
    return lock_seconds_left(_account_unlock_keys(user))


def locked_user_ids(users):
    """Ids of the given users whose password sign-in is locked right now."""
    now = _now()
    users = list(users)
    keys = {_until_key(key): user.pk for user in users for key in _account_unlock_keys(user)}
    found = cache.get_many(list(keys))
    return {keys[key] for key, until in found.items() if until and until > now}


def unlock_account(user):
    """End a sign-in lock now (Admin action). Returns whether one was active."""
    keys = _account_unlock_keys(user)
    was_locked = lock_seconds_left(keys) > 0
    _forget(keys)
    return was_locked



def issue_otp_challenge(user):
    """A signed, expiring proof that this user passed the password step."""
    return signing.dumps({"uid": user.pk}, salt=CHALLENGE_SALT)


def read_otp_challenge(token):
    """Return the user id from a valid challenge, else None."""
    try:
        data = signing.loads(str(token or ""), salt=CHALLENGE_SALT, max_age=CHALLENGE_MAX_AGE)
    except signing.BadSignature:
        return None
    return data.get("uid") if isinstance(data, dict) else None


def _used_key(token):
    return "staff-otp-challenge-used:" + hashlib.sha256(str(token).encode()).hexdigest()


def otp_challenge_used(token):
    """Whether this challenge already signed someone in."""
    return cache.get(_used_key(token)) is not None


def consume_otp_challenge(token):
    """Mark the challenge used; False if another request used it first (single use)."""
    return cache.add(_used_key(token), 1, CHALLENGE_MAX_AGE)


def otp_required_for_staff():
    return bool(getattr(settings, "STAFF_LOGIN_REQUIRE_OTP", False))
