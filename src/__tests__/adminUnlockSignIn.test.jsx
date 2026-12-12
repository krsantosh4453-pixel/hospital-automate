import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { MemoryRouter } from "react-router-dom"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"

// Admin > Users: a staff member locked out after failed sign-ins shows
// "Sign-in locked"; only an Admin gets "Unlock sign-in" (the server also
// refuses anyone else: users/staff_admin.py StaffSignInLockView).
const role = vi.hoisted(() => ({ activeRoleName: "Admin" }))
const users = vi.hoisted(() => ({
  list: vi.fn(),
  unlockSignIn: vi.fn(async () => ({ was_locked: true })),
}))

// One stable object, as the real context provides: a new one per render
// would re-run the page's load effect forever.
const patientContext = vi.hoisted(() => ({ selectedHospital: { id: 7, name: "Synthetic General" } }))
vi.mock("../assets/context/PatientContext.jsx", () => ({ usePatient: () => patientContext }))
vi.mock("../assets/context/RoleContext.jsx", () => ({ useRole: () => role }))
vi.mock("../services/api.js", () => ({
  default: { users, departments: { list: vi.fn(async () => []) } },
}))

import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import Users from "../pages/admin/Users.jsx"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

const LOCKED = {
  id: 41, username: "nurse.synthetic", name: "Nurse Synthetic", email: "", phone: "", employee_id: "",
  invite_pending: false, sign_in_locked: true,
  membership: { hospital: 7, role: "Nurse", department: null, is_active: true },
}

let host
let root

beforeEach(() => {
  vi.clearAllMocks()
  users.list.mockResolvedValue({ staff: [LOCKED] })
  host = document.createElement("div")
  document.body.appendChild(host)
  root = createRoot(host)
})

afterEach(() => {
  act(() => root.unmount())
  host.remove()
})

const flush = () => act(() => new Promise((resolve) => setTimeout(resolve, 0)))
const unlockButton = () => [...host.querySelectorAll("button")].find((b) => b.textContent.trim() === "Unlock sign-in")

async function render() {
  await act(async () =>
    root.render(
      <LanguageProvider>
        <MemoryRouter>
          <Users />
        </MemoryRouter>
      </LanguageProvider>,
    ),
  )
  await flush()
}

describe("unlocking a staff member's sign-in", () => {
  it("shows the lock and lets an Admin end it", async () => {
    role.activeRoleName = "Admin"
    await render()
    expect(host.textContent).toContain("Sign-in locked")

    users.list.mockResolvedValue({ staff: [{ ...LOCKED, sign_in_locked: false }] })
    await act(async () => unlockButton().dispatchEvent(new MouseEvent("click", { bubbles: true })))
    await flush()

    expect(users.unlockSignIn).toHaveBeenCalledWith(41)
    expect(host.textContent).toContain("Nurse Synthetic can sign in again.")
    expect(host.textContent).not.toContain("Sign-in locked")
  })

  it("shows the lock but no unlock button to a Hospital Manager", async () => {
    role.activeRoleName = "Hospital Manager"
    await render()
    expect(host.textContent).toContain("Sign-in locked")
    expect(unlockButton()).toBeUndefined()
  })
})
