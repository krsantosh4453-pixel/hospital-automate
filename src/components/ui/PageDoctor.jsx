import { useEffect, useId, useRef, useState } from "react"
import doctorPortrait from "../../assets/home/banner-doctor.webp"
import { useLanguage } from "../../assets/context/LanguageContext.jsx"
import "./PageDoctor.css"

const MAX_TILT_DEG = 10

/* Greeting lines kept here so the component works without dictionary entries. */
const COPY = {
  en: { hello: "Hello! 👋", youAreOn: "You are on", label: "Doctor guide: show page help", hint: "Tap me again to close." },
  hi: { hello: "नमस्ते! 👋", youAreOn: "आप इस पेज पर हैं:", label: "डॉक्टर गाइड: पेज की मदद देखें", hint: "बंद करने के लिए फिर से दबाएँ।" },
}

/**
 * Interactive doctor portrait shown at the left of every page title.
 * It tilts towards the pointer, and a click or Enter opens a small speech
 * bubble that names the page and repeats its description.
 * @param {{ title: string, description?: import("react").ReactNode }} props
 */
function PageDoctor({ title, description }) {
  const { language } = useLanguage()
  const copy = COPY[language] ?? COPY.en
  const [open, setOpen] = useState(false)
  const rootRef = useRef(null)
  const cardRef = useRef(null)
  const bubbleId = useId()

  // Close the bubble on Escape or a click elsewhere.
  useEffect(() => {
    if (!open) return undefined
    const onKey = (event) => event.key === "Escape" && setOpen(false)
    const onPointer = (event) => {
      if (!rootRef.current?.contains(event.target)) setOpen(false)
    }
    document.addEventListener("keydown", onKey)
    document.addEventListener("pointerdown", onPointer)
    return () => {
      document.removeEventListener("keydown", onKey)
      document.removeEventListener("pointerdown", onPointer)
    }
  }, [open])

  const onMove = (event) => {
    const card = cardRef.current
    if (!card || event.pointerType !== "mouse") return
    const box = card.getBoundingClientRect()
    const x = (event.clientX - box.left) / box.width - 0.5
    const y = (event.clientY - box.top) / box.height - 0.5
    card.style.setProperty("--tilt-x", `${(-y * MAX_TILT_DEG).toFixed(2)}deg`)
    card.style.setProperty("--tilt-y", `${(x * MAX_TILT_DEG).toFixed(2)}deg`)
  }
  const onLeave = () => {
    cardRef.current?.style.setProperty("--tilt-x", "0deg")
    cardRef.current?.style.setProperty("--tilt-y", "0deg")
  }

  return (
    <div ref={rootRef} className="page-doctor relative shrink-0 self-center">
      <button
        ref={cardRef}
        type="button"
        onClick={() => setOpen((value) => !value)}
        onPointerMove={onMove}
        onPointerLeave={onLeave}
        aria-label={copy.label}
        aria-expanded={open}
        aria-controls={bubbleId}
        className="page-doctor__card relative block h-20 w-20 overflow-hidden rounded-2xl sm:h-[118px] sm:w-[118px] lg:h-[146px] lg:w-[146px]"
      >
        <img src={doctorPortrait} alt="" className="h-full w-full object-cover object-top" draggable="false" />
        <span className="page-doctor__shine" aria-hidden="true" />
      </button>
      <span className="page-doctor__status" aria-hidden="true" />
      {open && (
        <div id={bubbleId} role="status" className="page-doctor__bubble absolute left-0 top-full z-40 mt-3 w-64 rounded-xl p-3 text-left sm:left-full sm:top-1/2 sm:mt-0 sm:ml-3 sm:w-72">
          <p className="text-sm font-semibold text-white">{copy.hello}</p>
          <p className="mt-1 text-[13px] text-white/90">
            {copy.youAreOn} <strong className="text-[#7fe7f5]">{title}</strong>
          </p>
          {description && <p className="mt-1 text-[13px] leading-5 text-white/80">{description}</p>}
          <p className="mt-2 text-[11px] text-white/60">{copy.hint}</p>
        </div>
      )}
    </div>
  )
}

export default PageDoctor
