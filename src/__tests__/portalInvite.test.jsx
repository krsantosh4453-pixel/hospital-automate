import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { MemoryRouter, Route, Routes } from "react-router-dom"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"

// Desk-registered patients get portal access by an e-mailed invitation
// (users/portal_invite.py): the desk sends it, the patient sets a password.
vi.mock("../services/api.js", () => ({
  default: { portalInvite: { send: vi.fn(), get: vi.fn(), accept: vi.fn() } },
}))

import api from "../services/api.js"
import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import PortalInviteCard from "../components/patients/PortalInviteCard.jsx"
import PatientPortalInvite from "../pages/PatientPortalInvite.jsx"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

let host
let root
const flush = (ms = 0) => act(() => new Promise((resolve) => setTimeout(resolve, ms)))
const $ = (selector) => document.body.querySelector(selector)
const $$ = (selector) => [...document.body.querySelectorAll(selector)]
const button = (label) => $$("button").find((b) => b.textContent.trim() === label)
const text = () => document.body.textContent

function type(element, value) {
  act(() => {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set.call(element, value)
    element.dispatchEvent(new Event("input", { bubbles: true }))
  })
}

async function render(node, path = "/") {
  await act(async () => {
    root.render(
      <LanguageProvider>
        <MemoryRouter initialEntries={[path]}>{node}</MemoryRouter>
      </LanguageProvider>,
    )
  })
  await flush()
}

async function submit(label) {
  await act(async () => button(label).click())
  await flush()
}

beforeEach(() => {
  localStorage.setItem("hms_language", "en")
  host = document.createElement("div")
  document.body.appendChild(host)
  root = createRoot(host)
  vi.clearAllMocks()
})

afterEach(() => {
  act(() => root.unmount())
  host.remove()
})

describe("PortalInviteCard (front desk)", () => {
  it("sends the invitation for this patient and hospital and shows the result", async () => {
    api.portalInvite.send.mockResolvedValue({ emailed: true, message: "Portal invitation sent." })
    await render(<PortalInviteCard patientId={7} hospitalId={4} />)
    expect(button("Send portal invitation").disabled).toBe(true)
    type($("input[type=email]"), "  asha@example.test ")
    await submit("Send portal invitation")
    expect(api.portalInvite.send).toHaveBeenCalledWith(7, 4, "asha@example.test")
    expect(text()).toContain("Portal invitation sent.")
  })

  it("shows the server's refusal", async () => {
    api.portalInvite.send.mockRejectedValue(new Error("This patient already has portal access."))
    await render(<PortalInviteCard patientId={7} hospitalId={4} />)
    type($("input[type=email]"), "asha@example.test")
    await submit("Send portal invitation")
    expect(text()).toContain("This patient already has portal access.")
  })
})

describe("PatientPortalInvite page (patient)", () => {
  const page = (
    <Routes>
      <Route path="/portal-invite/:uid/:token" element={<PatientPortalInvite />} />
    </Routes>
  )

  it("sets the password from the link, then points to patient sign-in", async () => {
    api.portalInvite.get.mockResolvedValue({ name: "Asha Rao", email: "asha@example.test" })
    api.portalInvite.accept.mockResolvedValue({ message: "Password set." })
    await render(page, "/portal-invite/MQ/tok-123")
    expect(api.portalInvite.get).toHaveBeenCalledWith("MQ", "tok-123")
    expect(text()).toContain("Asha Rao")
    expect($$("input")[0].value).toBe("asha@example.test")

    const [, password, confirm] = $$("input")
    type(password, "Ward-Round-2026!")
    type(confirm, "Ward-Round-2026?")
    await submit("Set password")
    expect(api.portalInvite.accept).not.toHaveBeenCalled()
    expect(text()).toContain("The two passwords do not match.")

    type(confirm, "Ward-Round-2026!")
    await submit("Set password")
    expect(api.portalInvite.accept).toHaveBeenCalledWith("MQ", "tok-123", {
      password: "Ward-Round-2026!",
      confirm_password: "Ward-Round-2026!",
    })
    expect(text()).toContain("Your password is set.")
    expect($("a[href='/patient-login']")).not.toBeNull()
  })

  it("explains an invalid or used link and offers no form", async () => {
    api.portalInvite.get.mockRejectedValue(new Error("This invitation link is invalid or has expired."))
    await render(page, "/portal-invite/MQ/old")
    expect(text()).toContain("This invitation link is invalid or has expired.")
    expect(button("Set password")).toBeUndefined()
  })
})
