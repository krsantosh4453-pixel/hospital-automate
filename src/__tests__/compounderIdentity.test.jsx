import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"

// The Compounder page showed a hard-coded staff member ("Rakesh Kumar") and
// derived "Admin" from that fake record. It must show the signed-in user and
// their role at the selected hospital.
const auth = { user: null }
vi.mock("../assets/context/AuthContext.jsx", () => ({ useAuth: () => auth }))
vi.mock("../assets/context/PatientContext.jsx", () => ({
  usePatient: () => ({ selectedHospital: { id: 1, name: "City Hospital" } }),
}))
vi.mock("../components/Toast.jsx", () => ({
  useToast: () => ({ success: vi.fn(), warning: vi.fn(), error: vi.fn(), info: vi.fn() }),
}))
vi.mock("../services/api.js", () => ({
  default: { compounder: { list: vi.fn(() => Promise.resolve([])), create: vi.fn() } },
}))

import { MemoryRouter } from "react-router-dom"
import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import Compounder from "../pages/Compounter.jsx"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

let host
let root
const flush = () => act(() => new Promise((resolve) => setTimeout(resolve, 0)))
const text = () => document.body.textContent

async function render() {
  await act(async () => root.render(<MemoryRouter><LanguageProvider><Compounder /></LanguageProvider></MemoryRouter>))
  await flush()
}
function signIn(hospitals, extra = {}) {
  auth.user = {
    user: { id: 7, username: "sita.v", first_name: "Sita", last_name: "Verma", email: "sita@example.test",
      phone: "9000001111", hospitals, ...extra },
  }
}
const addButton = () => [...document.body.querySelectorAll("button")].find((b) => b.textContent.includes("Add compounder"))

beforeEach(() => {
  host = document.createElement("div")
  document.body.appendChild(host)
  root = createRoot(host)
  auth.user = null
})
afterEach(() => {
  act(() => root.unmount())
  host.remove()
})

describe("Compounder page identity", () => {
  it("shows the signed-in compounder, never the old hard-coded staff member", async () => {
    signIn([{ id: 1, name: "City Hospital", role: "Compounder", department: "Pharmacy" }])
    await render()
    expect(text()).toContain("Sita Verma")
    expect(text()).not.toContain("Rakesh Kumar")
    expect(addButton()).toBeUndefined()
  })

  it("offers Add compounder to an Admin of the selected hospital", async () => {
    signIn([{ id: 1, name: "City Hospital", role: "Admin", department: null }])
    await render()
    expect(addButton()).toBeDefined()
  })

  it("does not treat an Admin role held at another hospital as Admin here", async () => {
    signIn([
      { id: 1, name: "City Hospital", role: "Compounder", department: null },
      { id: 2, name: "Rural Hospital", role: "Admin", department: null },
    ], { roles: ["Compounder", "Admin"] })
    await render()
    expect(addButton()).toBeUndefined()
  })

  it("shows no one else's details when the profile is missing", async () => {
    auth.user = null
    await render()
    expect(text()).not.toContain("Rakesh Kumar")
    expect(text()).not.toContain("rakesh@example.com")
    expect(text()).not.toContain("9876543210")
  })
})
