import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { MemoryRouter } from "react-router-dom"
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest"

// Staff sign-in asks GET /auth/staff/login/options/ first and skips the
// one-time-code step only when the server says codes are neither required
// nor available (the mobile app already does this: AuthService.staffSignIn).
// The server still enforces its policy: staff_login refuses a password when
// STAFF_LOGIN_REQUIRE_OTP is on.
const auth = vi.hoisted(() => ({
  staffLogin: vi.fn(async () => ({})),
  staffLoginStartOtp: vi.fn(),
  staffOtpVerify: vi.fn(),
  staffOtpResend: vi.fn(),
  applyDevelopmentAccess: vi.fn(),
  adoptExternalSession: vi.fn(),
  devBypassAvailable: false,
}))
const options = vi.hoisted(() => ({ fn: vi.fn() }))

vi.mock("../assets/context/AuthContext.jsx", () => ({ useAuth: () => auth }))
vi.mock("../assets/context/RoleContext.jsx", () => ({ useRole: () => ({}) }))
vi.mock("../services/api.js", () => ({
  default: {
    auth: {
      staffLoginOptions: (...args) => options.fn(...args),
      devLoginStatus: vi.fn(() => new Promise(() => {})),
      requestPasswordReset: vi.fn(),
      confirmPasswordReset: vi.fn(),
    },
  },
}))

import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import { loadHindiPages } from "../assets/i18n/loadHindiPages.js"
import StaffLogin from "../pages/StaffLogin.jsx"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

let host
let root

beforeAll(() => loadHindiPages())

beforeEach(() => {
  vi.clearAllMocks()
  auth.staffLogin.mockImplementation(async () => ({}))
  host = document.createElement("div")
  document.body.appendChild(host)
  root = createRoot(host)
})

afterEach(() => {
  act(() => root.unmount())
  host.remove()
  localStorage.removeItem("hms_language")
})

const flush = () => act(() => new Promise((resolve) => setTimeout(resolve, 0)))

async function render(language = "en") {
  localStorage.setItem("hms_language", language)
  await act(async () =>
    root.render(
      <LanguageProvider>
        <MemoryRouter initialEntries={["/staff-login"]}>
          <StaffLogin />
        </MemoryRouter>
      </LanguageProvider>,
    ),
  )
}

function setValue(input, value) {
  const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set
  act(() => {
    setter.call(input, value)
    input.dispatchEvent(new Event("input", { bubbles: true }))
  })
}

async function signIn() {
  const [username, password] = host.querySelectorAll("form input")
  setValue(username, "dr.synthetic")
  setValue(password, "synthetic-Pass-1")
  await act(async () => host.querySelector("form").dispatchEvent(new Event("submit", { bubbles: true, cancelable: true })))
  await flush()
}

describe("staff sign-in and the one-time-code step", () => {
  it("skips the code request when the server has codes switched off", async () => {
    options.fn.mockResolvedValue({ otp_required: false, otp_available: false })
    await render()
    await signIn()

    expect(options.fn).toHaveBeenCalledTimes(1)
    expect(auth.staffLoginStartOtp).not.toHaveBeenCalled()
    expect(auth.staffLogin).toHaveBeenCalledWith("dr.synthetic", "synthetic-Pass-1")
  })

  it("asks for a code when the server can send one", async () => {
    options.fn.mockResolvedValue({ otp_required: false, otp_available: true })
    auth.staffLoginStartOtp.mockResolvedValue({
      otp_required: true, challenge: "signed-synthetic", message: "OTP sent to your registered mobile number (******0001).",
    })
    await render()
    await signIn()

    expect(auth.staffLoginStartOtp).toHaveBeenCalledWith("dr.synthetic", "synthetic-Pass-1")
    expect(auth.staffLogin).not.toHaveBeenCalled()
    expect(host.textContent).toContain("Enter the code")
  })

  it("never skips the code step when the server requires one", async () => {
    options.fn.mockResolvedValue({ otp_required: true, otp_available: false })
    auth.staffLoginStartOtp.mockRejectedValue(Object.assign(new Error("Twilio Verify is not configured."), {
      body: { otp_unavailable: true },
    }))
    auth.staffLogin.mockRejectedValue(new Error("This hospital requires a one-time code. Use the OTP sign-in."))
    await render()
    await signIn()

    // The code step is tried first; the password fallback is refused by the server.
    expect(auth.staffLoginStartOtp).toHaveBeenCalled()
    expect(host.querySelector('[role="alert"]').textContent).toContain("requires a one-time code")
  })

  it("keeps the code-first flow when the options cannot be read", async () => {
    options.fn.mockRejectedValue(new Error("Network error"))
    auth.staffLoginStartOtp.mockResolvedValue({ otp_required: true, challenge: "signed-synthetic", message: "OTP sent (******0001)." })
    await render()
    await signIn()

    expect(auth.staffLoginStartOtp).toHaveBeenCalled()
    expect(auth.staffLogin).not.toHaveBeenCalled()
  })
})

describe("staff sign-in subtitle", () => {
  it("is in English", async () => {
    options.fn.mockResolvedValue({ otp_required: false, otp_available: false })
    await render("en")
    expect(host.textContent).toContain("Use your hospital staff account.")
  })

  it("is in Hindi", async () => {
    options.fn.mockResolvedValue({ otp_required: false, otp_available: false })
    await render("hi")
    expect(host.textContent).not.toContain("Use your hospital staff account.")
    expect(host.textContent).toContain("अपने अस्पताल स्टाफ़ खाते से साइन इन करें।")
  })
})
