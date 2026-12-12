import React, { act } from "react"
import { createRoot } from "react-dom/client"
import { afterEach, beforeAll, describe, expect, it } from "vitest"
import { useLanguage } from "../assets/context/LanguageContext.jsx"
import { LanguageProvider } from "../assets/context/LanguageProvider.jsx"
import { Button, PageHeader, Select, StatusBadge, TableWrap } from "../components/ui"
import StatCard from "../components/StatCard.jsx"
import HI_PAGES from "../assets/i18n/hiPages.js"
import { loadHindiPages } from "../assets/i18n/loadHindiPages.js"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

describe("Hindi page text (A17)", () => {
  let root
  let host

  // The page dictionary is loaded on demand; once loaded it renders at once.
  beforeAll(() => loadHindiPages())

  const render = (element) => {
    localStorage.setItem("hms_language", "hi")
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

  it("translates page titles, buttons and table headers, and keeps unknown text", () => {
    render(
      <>
        <PageHeader title="Radiology" description="Some text nobody translated" />
        <Button>Refresh</Button>
        <TableWrap><table><thead><tr><th>Patient</th><th>Accession</th></tr></thead></table></TableWrap>
      </>,
    )

    expect(host.querySelector("h1").textContent).toBe("रेडियोलॉजी")
    expect(host.textContent).toContain("Some text nobody translated")
    // The first button in a page header is the doctor guide; Refresh follows it.
    expect(host.querySelector("button:not(.page-doctor__card)").textContent).toBe("रीफ़्रेश करें")
    expect([...host.querySelectorAll("th")].map((th) => th.textContent)).toEqual(["मरीज़", "क्रमांक"])
  })

  it("fills names and numbers into translated sentences, in Hindi word order", () => {
    function Sentence() {
      const { t } = useLanguage()
      return (
        <>
          <p>{t("Signed in as {name}", { name: "Admin" })}</p>
          <p>{t("Nobody translated {count} things", { count: 3 })}</p>
        </>
      )
    }
    render(<Sentence />)

    const [signedIn, unknown] = host.querySelectorAll("p")
    expect(signedIn.textContent).toBe("Admin के रूप में साइन इन")
    expect(unknown.textContent).toBe("Nobody translated 3 things")
  })

  it("keeps every placeholder of the English sentence in its Hindi", () => {
    const names = (text) => [...text.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort()
    const broken = Object.entries(HI_PAGES).filter(([english, hindi]) =>
      !hindi.trim() || names(english).join() !== names(hindi).join())
    expect(broken).toEqual([])
  })

  it("translates server statuses whatever their spelling, and keeps unknown ones", () => {
    render(
      <>
        <StatusBadge status="in_progress" />
        <StatusBadge status="scheduled" />
        <StatusBadge status="Result Entered" />
        <StatusBadge status="quarantined" />
      </>,
    )

    expect([...host.querySelectorAll("span.capitalize")].map((s) => s.textContent))
      .toEqual(["प्रगति में", "निर्धारित", "परिणाम दर्ज", "quarantined"])
  })

  it("translates stat card labels but never the figure", () => {
    render(<StatCard title="Registered patients" value="Active" subtitle="Hospital patients" />)

    expect([...host.querySelectorAll("p")].map((p) => p.textContent))
      .toEqual(["पंजीकृत मरीज़", "Active", "अस्पताल के मरीज़"])
  })

  it("never changes the value an option submits", () => {
    render(
      <Select defaultValue="Sick leave" aria-label="Type">
        <option>Sick leave</option>
        <option value="Fitness">Fitness</option>
      </Select>,
    )

    const [implicit, explicit] = host.querySelectorAll("option")
    expect([implicit.value, implicit.textContent]).toEqual(["Sick leave", "Sick leave"])
    expect([explicit.value, explicit.textContent]).toEqual(["Fitness", "फ़िटनेस"])
  })
})
