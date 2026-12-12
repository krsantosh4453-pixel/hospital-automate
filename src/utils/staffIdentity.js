// The signed-in staff member's own identity at one hospital.
//
// Built only from the session's /api/auth/staff/me/ payload ({user: {...}}),
// or the flat user of the development sign-in. Role and department come from
// the membership at that hospital, so a role held at another hospital grants
// nothing here. Missing data stays blank: never a placeholder person.

const text = (value) => (value == null ? "" : String(value).trim())

/** Identity of `authUser` (useAuth().user) at `hospitalId`. */
export function signedInStaffAt(authUser, hospitalId) {
  const user = authUser?.user || authUser || {}
  const fullName = text(user.full_name) || [text(user.first_name), text(user.last_name)].filter(Boolean).join(" ")
  const membership = hospitalId == null
    ? null
    : (user.hospitals || []).find((h) => h != null && String(h.id) === String(hospitalId)) || null

  return {
    id: user.id ?? null,
    name: fullName || text(user.username),
    username: text(user.username),
    email: text(user.email),
    phone: text(user.phone),
    employeeId: text(user.employee_id),
    role: text(membership?.role),
    department: text(membership?.department),
    hospitalId: membership ? membership.id : null,
    isMember: Boolean(membership),
  }
}
