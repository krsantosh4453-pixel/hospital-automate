import { describe, expect, it } from "vitest"
import { signedInStaffAt } from "../utils/staffIdentity.js"

// The signed-in staff member's own identity for one hospital, from the
// /api/auth/staff/me/ payload ({user: {...}, roles, hospitals}).
const me = {
  user: {
    id: 7,
    username: "sita.v",
    email: "sita@example.test",
    first_name: "Sita",
    last_name: "Verma",
    phone: "9000001111",
    employee_id: "EMP-7",
    roles: ["Compounder", "Admin"],
    hospitals: [
      { id: 1, name: "City", role: "Compounder", department: "Pharmacy" },
      { id: 2, name: "Rural", role: "Admin", department: null },
    ],
  },
}

describe("signedInStaffAt", () => {
  it("uses the signed-in user's own name and contact details", () => {
    const who = signedInStaffAt(me, 1)
    expect(who).toMatchObject({
      id: 7, name: "Sita Verma", username: "sita.v", email: "sita@example.test",
      phone: "9000001111", employeeId: "EMP-7",
    })
  })

  it("takes role and department from the membership at the selected hospital only", () => {
    expect(signedInStaffAt(me, 1)).toMatchObject({ role: "Compounder", department: "Pharmacy", isMember: true })
    expect(signedInStaffAt(me, "2")).toMatchObject({ role: "Admin", department: "", isMember: true })
  })

  it("grants no role at a hospital the user is not a member of", () => {
    expect(signedInStaffAt(me, 99)).toMatchObject({ role: "", department: "", isMember: false })
  })

  it("falls back to the username, then to nothing — never to someone else's name", () => {
    const noName = { user: { ...me.user, first_name: "", last_name: "" } }
    expect(signedInStaffAt(noName, 1).name).toBe("sita.v")
    const bare = { user: { id: 3, hospitals: [] } }
    expect(signedInStaffAt(bare, 1).name).toBe("")
  })

  it("returns a blank identity when nobody is signed in", () => {
    for (const nobody of [null, undefined, {}]) {
      const who = signedInStaffAt(nobody, 1)
      expect(who).toMatchObject({ id: null, name: "", email: "", phone: "", role: "", isMember: false })
    }
  })

  it("accepts the flat user shape (development sign-in)", () => {
    const flat = { id: "dev", full_name: "Development Admin", hospitals: [{ id: 1, role: "Admin" }] }
    expect(signedInStaffAt(flat, 1)).toMatchObject({ id: "dev", name: "Development Admin", role: "Admin" })
  })
})
