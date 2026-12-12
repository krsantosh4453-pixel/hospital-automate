import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { afterEach, beforeAll, describe, expect, it } from "vitest"
import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import { loadHindiPages } from "../assets/i18n/loadHindiPages.js"
import { Field, PasswordInput } from "../components/ui"

// Show/hide password, adapted from Keycloak's login theme
// (themes/.../base/login/field.ftl: a labelled toggle button with aria-controls).
globalThis.IS_REACT_ACT_ENVIRONMENT = true

describe("PasswordInput", () => {
  let root
  let host

  beforeAll(() => loadHindiPages())

  const render = (element, language = "en") => {
    localStorage.setItem("hms_language", language)
    host = document.createElement("div")
    document.body.appendChild(host)
    root = createRoot(host)
    act(() => root.render(<LanguageProvider>{element}</LanguageProvider>))
  }

  afterEach(() => {
    act(() => root.unmount())
    host.remove()
    localStorage.removeItem("hms_language")
  })

  const input = () => host.querySelector("input")
  const toggle = () => host.querySelector("button")
  const click = (element) => act(() => element.dispatchEvent(new MouseEvent("click", { bubbles: true, button: 0 })))

  it("starts hidden and reveals and hides the password on demand", () => {
    render(<PasswordInput value="s3cret" onChange={() => {}} autoComplete="current-password" />)

    expect(input().type).toBe("password")
    expect(toggle().getAttribute("aria-label")).toBe("Show password")
    expect(toggle().getAttribute("aria-pressed")).toBe("false")
    expect(toggle().getAttribute("aria-controls")).toBe(input().id)
    expect(toggle().type).toBe("button")

    click(toggle())
    expect(input().type).toBe("text")
    expect(toggle().getAttribute("aria-label")).toBe("Hide password")
    expect(toggle().getAttribute("aria-pressed")).toBe("true")

    click(toggle())
    expect(input().type).toBe("password")
  })

  it("keeps the label, hint and required wiring that Field adds", () => {
    render(
      <Field label="Password" hint="At least 8 characters." required>
        <PasswordInput value="" onChange={() => {}} autoComplete="new-password" />
      </Field>,
    )

    const label = host.querySelector("label")
    expect(label.getAttribute("for")).toBe(input().id)
    expect(input().required).toBe(true)
    expect(input().getAttribute("aria-describedby")).toBe(`${input().id}-hint`)
    expect(input().getAttribute("autocomplete")).toBe("new-password")
  })

  it("does not submit the form it sits in", () => {
    let submitted = false
    render(
      <form onSubmit={(e) => { e.preventDefault(); submitted = true }}>
        <PasswordInput value="x" onChange={() => {}} />
      </form>,
    )
    click(toggle())
    expect(submitted).toBe(false)
  })

  it("is disabled together with its input", () => {
    render(<PasswordInput value="x" onChange={() => {}} disabled />)
    expect(input().disabled).toBe(true)
    expect(toggle().disabled).toBe(true)
  })

  it("speaks Hindi when the interface is in Hindi", () => {
    render(<PasswordInput value="x" onChange={() => {}} />, "hi")
    expect(toggle().getAttribute("aria-label")).toBe("पासवर्ड दिखाएँ")
    click(toggle())
    expect(toggle().getAttribute("aria-label")).toBe("पासवर्ड छिपाएँ")
  })
})
