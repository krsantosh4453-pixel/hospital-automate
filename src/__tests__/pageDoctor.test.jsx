import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { afterEach, describe, expect, it } from "vitest"
import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import { PageHeader } from "../components/ui"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

describe("doctor guide beside page titles", () => {
  let root
  let host

  const render = (element) => {
    host = document.createElement("div")
    document.body.appendChild(host)
    root = createRoot(host)
    act(() => root.render(<LanguageProvider>{element}</LanguageProvider>))
  }

  afterEach(() => {
    act(() => root.unmount())
    host.remove()
  })

  const guide = () => host.querySelector("button.page-doctor__card")

  it("shows the doctor portrait to the left of the page title", () => {
    // Arrange / Act
    render(<PageHeader title="Pharmacy" description="Dispensing and medicine stock." />)

    // Assert
    const button = guide()
    expect(button).not.toBeNull()
    expect(button.getAttribute("aria-expanded")).toBe("false")
    expect(button.compareDocumentPosition(host.querySelector("h1")) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy()
  })

  it("opens a bubble naming the page on click and closes it with Escape", () => {
    // Arrange
    render(<PageHeader title="Pharmacy" description="Dispensing and medicine stock." />)

    // Act: open
    act(() => guide().click())

    // Assert: open
    const bubble = host.querySelector('[role="status"]')
    expect(guide().getAttribute("aria-expanded")).toBe("true")
    expect(bubble.textContent).toContain("Pharmacy")
    expect(bubble.textContent).toContain("Dispensing and medicine stock.")

    // Act: Escape
    act(() => document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" })))

    // Assert: closed
    expect(host.querySelector('[role="status"]')).toBeNull()
    expect(guide().getAttribute("aria-expanded")).toBe("false")
  })

  it("can be left out with hideDoctor", () => {
    render(<PageHeader title="Pharmacy" hideDoctor />)
    expect(guide()).toBeNull()
  })
})
