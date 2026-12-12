import { useMemo, useState } from "react"
import { ChevronLeft, ChevronRight } from "lucide-react"
import { useLanguage } from "../../assets/context/LanguageContext.jsx"

const DAY_MS = 86400000
const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

/** "YYYY-MM-DD" → a UTC-noon Date, so the weekday never shifts with the time zone. */
const parseIso = (iso) => new Date(`${iso}T12:00:00Z`)
const toIso = (date) => date.toISOString().slice(0, 10)
/** 0 = Monday … 6 = Sunday, the same numbering as the server's working_days. */
const mondayWeekday = (date) => (date.getUTCDay() + 6) % 7

/** The 42 cells (6 weeks, Monday first) of the month that contains `monthIso`. */
function monthCells(monthIso) {
  const first = parseIso(`${monthIso.slice(0, 7)}-01`)
  const gridStart = first.getTime() - mondayWeekday(first) * DAY_MS
  return Array.from({ length: 42 }, (_, i) => new Date(gridStart + i * DAY_MS))
}

function shiftMonth(monthIso, step) {
  const date = parseIso(`${monthIso.slice(0, 7)}-01`)
  date.setUTCMonth(date.getUTCMonth() + step)
  return toIso(date)
}

/**
 * Month calendar for picking an appointment day. Days before `min`, after
 * `max`, or outside the doctor's `workingDays` (0 = Monday … 6 = Sunday) are
 * shown but cannot be chosen. The server still checks every booking.
 * @param {{ value: string, onChange: (iso: string) => void, min?: string, max?: string,
 *   workingDays?: number[] | null, today?: string, label?: string }} props
 */
function DateCalendar({ value, onChange, min, max, workingDays, today, label = "Choose a date" }) {
  const { t, language } = useLanguage()
  const [month, setMonth] = useState(value || today || min || toIso(new Date()))
  // Follow the chosen day when it changes from outside (typed date, doctor change).
  const [lastValue, setLastValue] = useState(value)
  if (value !== lastValue) {
    setLastValue(value)
    if (value && value.slice(0, 7) !== month.slice(0, 7)) setMonth(value)
  }

  const cells = useMemo(() => monthCells(month), [month])
  const locale = language === "hi" ? "hi-IN" : "en-IN"
  const monthTitle = new Intl.DateTimeFormat(locale, { month: "long", year: "numeric", timeZone: "UTC" }).format(parseIso(month))
  const fullDate = new Intl.DateTimeFormat(locale, { weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "UTC" })
  const hasRule = Array.isArray(workingDays) && workingDays.length > 0

  const isAllowed = (iso, date) =>
    (!min || iso >= min) && (!max || iso <= max) && (!hasRule || workingDays.includes(mondayWeekday(date)))

  const prevMonth = shiftMonth(month, -1)
  const nextMonth = shiftMonth(month, 1)
  const canGoBack = !min || prevMonth.slice(0, 7) >= min.slice(0, 7)
  const canGoForward = !max || nextMonth.slice(0, 7) <= max.slice(0, 7)

  return (
    <div className="rounded-2xl border border-[#34d399]/35 bg-gradient-to-b from-[#0f5f57] to-[#0a3f3b] p-3 shadow-[0_10px_30px_-14px_rgb(0_0_0/0.7),inset_0_1px_0_rgb(255_255_255/0.12)]" role="group" aria-label={t(label)}>
      <div className="mb-2 flex items-center justify-between">
        <button
          type="button"
          onClick={() => setMonth(prevMonth)}
          disabled={!canGoBack}
          className="rounded-lg p-1.5 text-[#a7f3d0] hover:bg-[rgb(255_255_255/0.12)] hover:text-white disabled:opacity-30 disabled:hover:bg-transparent"
          aria-label={t("Previous month")}
        >
          <ChevronLeft size={18} aria-hidden="true" />
        </button>
        <p className="text-[15px] font-semibold tracking-wide text-white" aria-live="polite">{monthTitle}</p>
        <button
          type="button"
          onClick={() => setMonth(nextMonth)}
          disabled={!canGoForward}
          className="rounded-lg p-1.5 text-[#a7f3d0] hover:bg-[rgb(255_255_255/0.12)] hover:text-white disabled:opacity-30 disabled:hover:bg-transparent"
          aria-label={t("Next month")}
        >
          <ChevronRight size={18} aria-hidden="true" />
        </button>
      </div>

      <div className="grid grid-cols-7 gap-1 text-center">
        {WEEKDAYS.map((day, i) => (
          <span
            key={day}
            className={`pb-1 text-[11px] font-semibold uppercase tracking-wide ${hasRule && !workingDays.includes(i) ? "text-[rgb(255_255_255/0.3)]" : "text-[#6ee7b7]"}`}
            aria-hidden="true"
          >
            {t(day)}
          </span>
        ))}
        {cells.map((date) => {
          const iso = toIso(date)
          const inMonth = iso.slice(0, 7) === month.slice(0, 7)
          const allowed = isAllowed(iso, date)
          const selected = iso === value
          let tone = "text-[rgb(255_255_255/0.22)]"
          if (selected) tone = "bg-gradient-to-b from-[#34d399] to-[#059669] font-bold text-white shadow-[0_6px_16px_-6px_rgb(16_185_129/0.9)] ring-2 ring-[#a7f3d0]"
          else if (allowed) tone = `${inMonth ? "text-white" : "text-[rgb(255_255_255/0.55)]"} bg-[rgb(255_255_255/0.08)] ring-1 ring-[rgb(110_231_183/0.25)] hover:-translate-y-0.5 hover:bg-[rgb(52_211_153/0.3)]`
          return (
            <button
              key={iso}
              type="button"
              disabled={!allowed}
              onClick={() => onChange(iso)}
              aria-pressed={selected}
              aria-label={fullDate.format(date)}
              className={`relative h-9 rounded-xl text-[13px] font-medium transition-all disabled:cursor-not-allowed ${tone}`}
            >
              {date.getUTCDate()}
              {iso === today && (
                <span className={`absolute bottom-1 left-1/2 h-1 w-1 -translate-x-1/2 rounded-full ${selected ? "bg-white" : "bg-[#6ee7b7]"}`} aria-hidden="true" />
              )}
            </button>
          )
        })}
      </div>

      <div className="mt-3 flex flex-wrap items-center gap-x-4 gap-y-1 text-[11px] text-[rgb(255_255_255/0.75)]" aria-hidden="true">
        <span className="flex items-center gap-1.5"><span className="h-2.5 w-2.5 rounded bg-[#10b981]" />{t("Selected")}</span>
        <span className="flex items-center gap-1.5"><span className="h-1.5 w-1.5 rounded-full bg-[#6ee7b7]" />{t("Today")}</span>
        <span className="flex items-center gap-1.5"><span className="h-2.5 w-2.5 rounded bg-[rgb(255_255_255/0.15)] ring-1 ring-[rgb(110_231_183/0.4)]" />{t("Available")}</span>
        <span className="flex items-center gap-1.5"><span className="h-2.5 w-2.5 rounded border border-dashed border-[rgb(255_255_255/0.3)]" />{t("Not available")}</span>
      </div>
    </div>
  )
}

export default DateCalendar
