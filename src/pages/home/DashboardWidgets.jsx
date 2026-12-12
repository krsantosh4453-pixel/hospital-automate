import { Link } from "react-router-dom"
import { CalendarDays, ChevronRight } from "lucide-react"
import { useLanguage } from "../../assets/context/LanguageContext.jsx"
import bannerDoctor from "../../assets/home/banner-doctor.webp"
import bannerHeart from "../../assets/home/banner-heart.webp"
import bannerHospital from "../../assets/home/banner-hospital.webp"
import "./dashboard.css"

/*
 * Building blocks for the signed-in staff dashboard (Home.jsx), styled after
 * the reference admin design: a welcome banner, glossy stat tiles and glassy
 * teal cards with cyan edges.
 */

/**
 * Full-width welcome strip under the header.
 * @param {{ greeting: string, name?: string, today: string, hospitalName: string, roleName?: string }} props
 */
export function WelcomeBanner({ greeting, name, today, hospitalName, roleName }) {
  const { t } = useLanguage()
  return (
    <section className="dash-banner relative -mx-4 -mt-5 flex min-h-[127px] items-center overflow-hidden sm:-mx-6 sm:-mt-6 lg:-mx-8" aria-label={t("Welcome")}>
      <img src={bannerDoctor} alt="" aria-hidden="true" className="dash-banner__doctor hidden h-[127px] w-auto shrink-0 select-none md:block" />
      <span className="mx-6 hidden h-[76px] w-px shrink-0 bg-white/70 md:block" aria-hidden="true" />
      <div className="relative z-10 min-w-0 flex-1 px-5 py-5 md:px-0">
        <h1 className="text-2xl font-semibold leading-tight text-white sm:text-[31px]">
          {name ? (
            <>
              {t(greeting)}, <span className="text-[#3fd8f2]">{name}</span>
            </>
          ) : (
            t(greeting)
          )}
        </h1>
        <p className="mt-2 flex flex-wrap items-center gap-x-2.5 gap-y-1 text-sm text-white/95 sm:text-[17px]">
          <CalendarDays size={20} aria-hidden="true" />
          <span>{today}</span>
          <span className="text-white/70" aria-hidden="true">|</span>
          <span className="font-medium">
            {hospitalName}
            {roleName ? ` - ${t(roleName)}` : ""}
          </span>
        </p>
      </div>
      <img src={bannerHeart} alt="" aria-hidden="true" className="dash-banner__heart hidden h-[96px] w-auto shrink-0 select-none min-[1700px]:block" />
      <p className="relative z-10 ml-6 hidden shrink-0 text-[17px] font-semibold italic text-white 2xl:block">
        {t("Better Healthcare. Healthier Community.")}
      </p>
      <img src={bannerHospital} alt="" aria-hidden="true" className="dash-banner__hospital hidden h-[127px] w-auto shrink-0 select-none lg:block" />
    </section>
  )
}

const TILE_TONES = {
  blue: "from-[#22b6ec] to-[#0b78c9]",
  indigo: "from-[#3a8ee0] to-[#1a5bb8]",
  olive: "from-[#8f8236] to-[#5c5422]",
  green: "from-[#35dcb0] to-[#0f9e78]",
}

/**
 * Stat tile with a glossy coloured icon, the figure, a hint and a chevron link.
 * @param {{ icon: import("react").ComponentType, tone?: string, label: string, value: string|null, hint?: string, to?: string|null }} props
 */
export function DashStatTile({ icon: Icon, tone = "blue", label, value, hint, to }) {
  const { t } = useLanguage()
  const shown = value === null || value === undefined || value === "" ? "—" : value
  return (
    <div className="dash-glass relative flex min-h-[102px] items-center gap-4 rounded-2xl p-3.5 pr-4">
      <span
        className={`flex h-[72px] w-[72px] shrink-0 items-center justify-center rounded-xl bg-gradient-to-b text-white shadow-[inset_0_1px_0_rgb(255_255_255/0.35),0_6px_14px_-6px_rgb(0_0_0/0.5)] ${TILE_TONES[tone] ?? TILE_TONES.blue}`}
      >
        <Icon size={34} strokeWidth={2} aria-hidden="true" />
      </span>
      <div className="min-w-0 flex-1">
        <p className="truncate text-[15px] font-semibold text-white">{t(label)}</p>
        <p className="mt-0.5 text-[28px] font-bold leading-8 text-white tabular-nums">{shown}</p>
        {hint && <p className="mt-0.5 truncate text-[13px] text-white/85">{t(hint)}</p>}
      </div>
      {to && (
        <Link
          to={to}
          className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#1091a3]/60 text-white ring-1 ring-[#5fd3e0]/40 hover:bg-[#1091a3]"
          aria-label={`${t("Open")} ${t(label)}`}
        >
          <ChevronRight size={22} strokeWidth={2.5} aria-hidden="true" />
        </Link>
      )}
    </div>
  )
}

/** Rounded "Open ›" / "View all" pill used in card headers. */
export function DashPillLink({ to, children }) {
  return (
    <Link
      to={to}
      className="inline-flex h-9 items-center gap-1 rounded-full border border-[#3fc4d8]/40 bg-[#036f86]/70 px-4 text-[15px] font-semibold text-white hover:bg-[#036f86]"
    >
      {children}
    </Link>
  )
}

/**
 * Card heading with a plain line icon, title, optional description and actions.
 * @param {{ icon: import("react").ComponentType, title: string, description?: string, actions?: import("react").ReactNode }} props
 */
export function DashCardHeader({ icon: Icon, title, description, actions }) {
  const { t } = useLanguage()
  return (
    <div className="flex items-start justify-between gap-3 border-b border-white/15 px-5 py-3.5">
      <div className="flex min-w-0 items-start gap-3">
        <Icon size={26} className="mt-0.5 shrink-0 text-white" aria-hidden="true" />
        <div className="min-w-0">
          <h2 className="text-[18px] font-bold leading-7 text-white">{t(title)}</h2>
          {description && <p className="text-[14px] text-white/85">{t(description)}</p>}
        </div>
      </div>
      {actions && <div className="flex shrink-0 items-center gap-2">{actions}</div>}
    </div>
  )
}

/** Inline "Open ›" link for a flow row. */
export function DashOpenLink({ to }) {
  const { t } = useLanguage()
  return (
    <Link to={to} className="inline-flex items-center gap-1 text-[15px] font-semibold text-white hover:underline">
      {t("Open")} <ChevronRight size={16} aria-hidden="true" />
    </Link>
  )
}
