import { Link, useLocation } from "react-router-dom"
import { useState, useEffect, useCallback, useRef } from "react"
import {
  BedDouble,
  CalendarDays,
  CalendarPlus,
  Bell,
  ChevronRight,
  ClipboardCheck,
  FlaskConical,
  Hospital,
  ListOrdered,
  Pill,
  ReceiptIndianRupee,
  Search,
  ShieldCheck,
  Siren,
  Stethoscope,
  UserPlus,
  UsersRound,
  Zap,
  Settings as SettingsIcon,
} from "lucide-react"

import { usePatient } from "../assets/context/PatientContext.jsx"
import { useAuth } from "../assets/context/AuthContext.jsx"
import { eligibleRolesFor, useRole } from "../assets/context/RoleContext.jsx"
import { useLanguage } from "../assets/context/LanguageContext.jsx"
import { roleHomeFor } from "../config/roleHomes.js"
import GuestHome from "./GuestHome.jsx"
import api from "../services/api.js"
import { Alert, Button, Card, EmptyState } from "../components/ui"
import {
  DashCardHeader,
  DashOpenLink,
  DashPillLink,
  DashStatTile,
  WelcomeBanner,
} from "./home/DashboardWidgets.jsx"

const inr = new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 0 })
const num = new Intl.NumberFormat("en-IN")

function greeting() {
  const h = new Date().getHours()
  if (h < 12) return "Good morning"
  if (h < 17) return "Good afternoon"
  return "Good evening"
}

/* Coloured dots with their counts, from real figures only. */
function FlowLegend({ parts }) {
  const { t } = useLanguage()
  return (
    <ul className="flex flex-wrap gap-x-7 gap-y-1.5">
      {parts.map((p) => (
        <li key={p.label} className="flex items-center gap-2 text-[15px] text-white">
          <span className={`h-2.5 w-2.5 rounded-full ${p.cls}`} aria-hidden="true" />
          {t(p.label)}
          <span className="font-bold tabular-nums">{num.format(p.value || 0)}</span>
        </li>
      ))}
    </ul>
  )
}

/* One glowing bar split into the same parts as its legend. */
function FlowBar({ parts, label }) {
  const { t } = useLanguage()
  const sum = parts.reduce((total, p) => total + (p.value || 0), 0)
  return (
    <div className="dash-bar my-3" role="img" aria-label={t(label)}>
      {sum > 0 &&
        parts.map((p) =>
          p.value > 0 ? <span key={p.label} className={`${p.cls} ${p.glow}`} style={{ width: `${(p.value / sum) * 100}%` }} /> : null,
        )}
    </div>
  )
}

function FlowRow({ icon: Icon, title, to, children }) {
  const { t } = useLanguage()
  return (
    <div className="px-5 py-3">
      <div className="mb-2 flex items-center justify-between">
        <p className="flex items-center gap-2.5 text-[16px] font-bold text-white">
          <Icon size={22} aria-hidden="true" />
          {t(title)}
        </p>
        {to && <DashOpenLink to={to} />}
      </div>
      {children}
    </div>
  )
}

/* Old StatTile tones mapped onto the dashboard's icon colours. */
const DASH_TONE = { brand: "blue", accent: "indigo", warning: "olive", success: "green", danger: "olive" }

function initials(name = "") {
  const parts = name.trim().split(/\s+/).filter(Boolean)
  return (parts.length > 1 ? parts[0][0] + parts[1][0] : (parts[0] || "?").slice(0, 1)).toUpperCase()
}

/* ---------------- Guest landing (development builds only) ---------------- */
/* ---------------- Staff dashboard ---------------- */
function Home() {
  const { isLoggedIn, patient, user } = useAuth()
  const { selectedHospital } = usePatient()
  const { canView, activeRoleName } = useRole()
  const { t, language } = useLanguage()
  const dateLocale = language === "hi" ? "hi-IN" : "en-IN"
  // null for Admin / Hospital Manager: they keep the full hospital dashboard.
  const roleHome = roleHomeFor(activeRoleName)
  // Set by ProtectedRoute when this role opened another department's page.
  const denied = useLocation().state?.denied

  const [dashboardStats, setDashboardStats] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  // Only the latest request may update the page: after sign-in the stored
  // hospital can be stale and its late 403 must not overwrite fresh figures.
  const latestRequest = useRef(0)

  const fetchStats = useCallback(async () => {
    // Visitors get no figures, so there is nothing to fetch for them.
    if (!isLoggedIn || !selectedHospital) return
    const requestId = ++latestRequest.current
    const isLatest = () => requestId === latestRequest.current
    setLoading(true)
    setError(null)
    try {
      const data = await api.home.stats(selectedHospital.id)
      if (isLatest()) setDashboardStats(data)
    } catch (err) {
      if (isLatest()) setError(err.message)
    } finally {
      if (isLatest()) setLoading(false)
    }
  }, [isLoggedIn, selectedHospital])

  useEffect(() => {
    fetchStats()
  }, [fetchStats])

  if (!isLoggedIn) return <GuestHome />

  if (!selectedHospital) {
    // An Admin account with no hospital yet (registered with the admin code) starts with setup.
    const memberOf = user?.user?.hospitals || user?.hospitals || []
    const newAdmin = (user?.user?.staff_role || user?.staff_role) === "Admin" && memberOf.length === 0
    return (
      <Card className="mx-auto mt-10 max-w-lg">
        <EmptyState
          icon={Hospital}
          title={patient?.name ? t("Welcome, {name}", { name: patient.name }) : t("Welcome")}
          description={
            newAdmin
              ? t("Add your hospital, its wards and beds, and invite your staff.")
              : t("Select a hospital from the header to see its dashboard.")
          }
          action={
            <Link
              to={newAdmin ? "/admin/setup" : "/hospital-selection"}
              className="inline-flex h-10 items-center rounded-lg bg-brand-600 px-4 text-sm font-medium text-white hover:bg-brand-700"
            >
              {t(newAdmin ? "Set up your hospital" : "Select hospital")}
            </Link>
          }
        />
      </Card>
    )
  }

  // All figures come from /api/home/stats/; nothing is estimated here.
  const stats = dashboardStats?.statistics || {}
  const v = (obj, key) => (dashboardStats ? obj?.[key] ?? 0 : null)
  const totalBeds = v(stats.beds, "total")
  const availableBeds = v(stats.beds, "available")
  const occupiedBeds = dashboardStats ? stats.beds?.occupied ?? Math.max((totalBeds || 0) - (availableBeds || 0), 0) : null
  const recentPatients = dashboardStats?.recent_patients || []

  const firstName = user?.first_name || user?.user?.first_name || user?.username || user?.user?.username
  const today = new Date().toLocaleDateString(dateLocale, { weekday: "long", day: "numeric", month: "long" })

  const fmt = (n) => (n === null ? null : num.format(n))
  const tiles = {
    patients: { icon: UsersRound, label: "Patients registered today", value: fmt(v(stats.patients, "today")),
      hint: dashboardStats ? t("{count} registered in total", { count: num.format(stats.patients?.total || 0) }) : undefined },
    appointments: { icon: CalendarDays, tone: "accent", label: "Appointments today", value: fmt(v(stats.appointments, "today")),
      hint: dashboardStats ? t("{count} pending", { count: num.format(stats.appointments?.pending || 0) }) : undefined },
    queue: { icon: ListOrdered, tone: "warning", label: "Waiting in queue", value: fmt(v(stats.queue, "waiting")),
      hint: dashboardStats && stats.queue?.current_token ? t("Now serving token {token}", { token: stats.queue.current_token }) : "No token being served" },
    beds: { icon: BedDouble, tone: "success", label: "Beds available", value: fmt(availableBeds),
      hint: dashboardStats ? t("{occupied} occupied of {total}", { occupied: num.format(occupiedBeds || 0), total: num.format(totalBeds || 0) }) : undefined },
    admissions: { icon: BedDouble, label: "Current admissions", value: fmt(v(stats.admissions, "current")) },
    labPending: { icon: FlaskConical, tone: "warning", label: "Lab tests pending", value: fmt(v(stats.laboratory, "pending")) },
    labUrgent: { icon: FlaskConical, tone: "warning", label: "Urgent lab tests", value: fmt(v(stats.laboratory, "urgent")) },
    labCompleted: { icon: ClipboardCheck, tone: "success", label: "Lab tests completed", value: fmt(v(stats.laboratory, "completed")) },
    billingPending: { icon: ReceiptIndianRupee, tone: "warning", label: "Invoices awaiting payment", value: fmt(v(stats.billing, "pending")) },
    revenueToday: { icon: ReceiptIndianRupee, tone: "success", label: "Collected today",
      value: dashboardStats ? inr.format(Number(stats.billing?.today_revenue || 0)) : null },
  }
  const tileLinks = {
    patients: ["/patients", "Patients"], appointments: ["/appointments", "Appointments"], queue: ["/queue", "Queue"],
    beds: ["/ipd", "IPD"], admissions: ["/ipd", "IPD"], labPending: ["/laboratory", "Laboratory"],
    labUrgent: ["/laboratory", "Laboratory"], labCompleted: ["/laboratory", "Laboratory"],
    billingPending: ["/billing", "Billing"], revenueToday: ["/billing", "Billing"],
  }
  const tileLink = (key) => {
    const [to, module] = tileLinks[key] || []
    return to && canView(module) ? to : null
  }
  const tileKeys = roleHome ? roleHome.tiles : ["patients", "appointments", "queue", "beds"]
  const showFlow = !roleHome || roleHome.showFlow
  const showRecentPatients = !roleHome || roleHome.showRecentPatients

  const attention = dashboardStats
    ? [
        canView("Emergency") && stats.emergency?.active > 0 && {
          tone: "danger", icon: Siren, to: "/emergency",
          text: t(stats.emergency.active === 1 ? "1 active emergency case" : "{count} active emergency cases", { count: stats.emergency.active }),
        },
        canView("Laboratory") && stats.laboratory?.urgent > 0 && {
          tone: "danger", icon: FlaskConical, to: "/laboratory",
          text: t(stats.laboratory.urgent === 1 ? "1 urgent lab test" : "{count} urgent lab tests", { count: stats.laboratory.urgent }),
        },
        canView("Queue") && stats.queue?.waiting > 0 && {
          tone: "warning", icon: ListOrdered, to: "/queue",
          text: t(stats.queue.waiting === 1 ? "1 patient waiting in the queue" : "{count} patients waiting in the queue", { count: stats.queue.waiting }),
        },
        canView("Laboratory") && stats.laboratory?.pending > 0 && {
          tone: "warning", icon: ClipboardCheck, to: "/laboratory",
          text: t(stats.laboratory.pending === 1 ? "1 lab test pending" : "{count} lab tests pending", { count: stats.laboratory.pending }),
        },
        canView("Billing") && stats.billing?.pending > 0 && {
          tone: "neutral", icon: ReceiptIndianRupee, to: "/billing",
          text: t(stats.billing.pending === 1 ? "1 invoice awaiting payment" : "{count} invoices awaiting payment", { count: stats.billing.pending }),
        },
        canView("IPD") && totalBeds > 0 && availableBeds === 0 && {
          tone: "warning", icon: BedDouble, to: "/ipd", text: t("No beds available"),
        },
      ].filter(Boolean)
    : []

  const allQuickActions = [
    { to: "/patients", icon: UserPlus, label: "Register patient", module: "Patients" },
    { to: "/appointments", icon: CalendarPlus, label: "New appointment", module: "Appointments" },
    { to: "/queue", icon: ListOrdered, label: "OPD queue", module: "Queue" },
    { to: "/consultation", icon: Stethoscope, label: "Start consultation", module: "Doctors" },
    { to: "/pharmacy", icon: Pill, label: "Dispense medicines", module: "Pharmacy" },
    { to: "/laboratory", icon: FlaskConical, label: "Lab worklist", module: "Laboratory" },
    { to: "/billing", icon: ReceiptIndianRupee, label: "Create invoice", module: "Billing" },
    { to: "/patients", icon: Search, label: "Find a patient", module: "Patients" },
  ]
  const quickActions = (roleHome ? roleHome.actions : allQuickActions).filter((a) => canView(a.module))

  const alertIconCls = {
    danger: "bg-[#ff5a4f] text-white",
    warning: "bg-[#f5b400] text-[#3b2a00]",
    neutral: "bg-[#4fd1e6] text-[#06323b]",
  }

  return (
    <div className="space-y-6">
      <WelcomeBanner
        greeting={greeting()}
        name={firstName}
        today={roleHome ? `${t(roleHome.title)} · ${today}` : today}
        hospitalName={selectedHospital.name}
        roleName={activeRoleName}
      />

      {error && (
        <Alert
          tone="danger"
          title="Dashboard figures could not be loaded"
          action={<Button size="sm" variant="secondary" onClick={fetchStats}>Retry</Button>}
        >
          {error}
        </Alert>
      )}

      {denied && (
        <Alert tone="warning" title="You are not eligible for that page">
          {t("{module} work is only for {roles}. You are signed in as {role}.", {
            module: t(denied),
            roles: eligibleRolesFor(denied).map((role) => t(role)).join(", "),
            role: t(activeRoleName),
          })}
        </Alert>
      )}

      {tileKeys.length > 0 && (
        <section aria-label={t("Today at a glance")} className="grid grid-cols-1 gap-4 sm:grid-cols-2 sm:gap-5 xl:grid-cols-4">
          {loading && !dashboardStats
            ? tileKeys.map((key) => <div key={key} className="skeleton h-[102px] rounded-2xl" />)
            : tileKeys.map((key) => {
                const { tone = "brand", ...tile } = tiles[key]
                return <DashStatTile key={key} {...tile} tone={DASH_TONE[tone]} to={tileLink(key)} />
              })}
        </section>
      )}

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-[minmax(0,1.6fr)_minmax(0,1fr)]">
        <div className="space-y-6">
          {showFlow && (
            <section className="dash-glass rounded-2xl">
              <DashCardHeader
                icon={CalendarDays}
                title="Today's patient flow"
                description="Live counts for the selected hospital."
                actions={canView("Queue") && <DashPillLink to="/queue">{t("Open")} <ChevronRight size={16} aria-hidden="true" /></DashPillLink>}
              />
              <div className="divide-y divide-white/15">
                <div className="px-5 py-3.5" aria-label={t("Queue status")}>
                  <FlowLegend
                    parts={[
                      { label: "Waiting", value: stats.queue?.waiting || 0, cls: "bg-amber-400" },
                      { label: "In consultation", value: stats.queue?.in_consultation || 0, cls: "bg-cyan-400" },
                      { label: "Completed", value: stats.queue?.completed || 0, cls: "bg-emerald-400" },
                    ]}
                  />
                </div>
                <FlowRow icon={UsersRound} title="Appointments" to={canView("Appointments") ? "/appointments" : null}>
                  {(() => {
                    const parts = [
                      { label: "Pending", value: stats.appointments?.pending || 0, cls: "bg-[#ffa21f]", glow: "text-[#ffa21f]" },
                      { label: "Completed", value: stats.appointments?.completed || 0, cls: "bg-emerald-400", glow: "text-emerald-400" },
                    ]
                    return (
                      <>
                        <FlowBar parts={parts} label="Appointment status" />
                        <FlowLegend parts={parts} />
                      </>
                    )
                  })()}
                </FlowRow>
                {canView("Laboratory") && (
                  <FlowRow icon={FlaskConical} title="Laboratory" to="/laboratory">
                    <FlowLegend
                      parts={[
                        { label: "Pending", value: stats.laboratory?.pending || 0, cls: "bg-pink-400" },
                        { label: "Completed", value: stats.laboratory?.completed || 0, cls: "bg-emerald-400" },
                        { label: "Urgent", value: stats.laboratory?.urgent || 0, cls: "bg-fuchsia-500" },
                      ]}
                    />
                  </FlowRow>
                )}
              </div>
            </section>
          )}

          {showRecentPatients && (
            <section className="dash-glass rounded-2xl">
              <DashCardHeader
                icon={UsersRound}
                title="Recently registered patients"
                actions={canView("Patients") && <DashPillLink to="/patients">{t("View all")}</DashPillLink>}
              />
              {recentPatients.length > 0 ? (
                <ul className="px-5 py-2">
                  {recentPatients.slice(0, 6).map((p) => (
                    <li key={p.id} className="flex items-center gap-4 py-1.5">
                      <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-[#0790ab] text-[15px] font-bold text-white shadow-[inset_0_1px_0_rgb(255_255_255/0.25)]" aria-hidden="true">
                        {initials(p.name)}
                      </span>
                      <div className="min-w-0 flex-1">
                        <p className="truncate text-[15px] font-bold text-white">{p.name}</p>
                        <p className="text-[13px] text-white/85 tabular-nums">
                          {p.uhid || p.patient_id || `ID ${p.id}`}
                          {p.gender ? ` · ${t(p.gender)}` : ""}
                          {p.age ? ` · ${t("{age} y", { age: p.age })}` : ""}
                        </p>
                      </div>
                      {p.created_at && (
                        <span className="text-[14px] text-white/90 tabular-nums">{new Date(p.created_at).toLocaleDateString(dateLocale)}</span>
                      )}
                    </li>
                  ))}
                </ul>
              ) : (
                <EmptyState compact icon={UsersRound} title={loading ? t("Loading…") : t("No patients registered yet")} />
              )}
            </section>
          )}
        </div>

        <div className="space-y-6">
          <section className="dash-glass rounded-2xl">
            <DashCardHeader icon={Bell} title="Needs attention" />
            {attention.length > 0 ? (
              <ul className="space-y-2.5 p-4">
                {attention.map((a) => (
                  <li key={a.text}>
                    <Link to={a.to} className={`dash-alert--${a.tone} flex items-center gap-3 rounded-xl px-3 py-2.5 hover:brightness-110`}>
                      <span className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-lg ${alertIconCls[a.tone]}`}>
                        <a.icon size={18} strokeWidth={2.4} aria-hidden="true" />
                      </span>
                      <span className="flex-1 text-[16px] font-semibold text-white">{a.text}</span>
                      <ChevronRight size={18} className="text-white" aria-hidden="true" />
                    </Link>
                  </li>
                ))}
              </ul>
            ) : (
              <EmptyState
                compact
                icon={ShieldCheck}
                title={loading && !dashboardStats ? t("Checking…") : t("Nothing needs attention")}
                description={dashboardStats ? t("No waiting patients, urgent tests or active emergencies right now.") : undefined}
              />
            )}
          </section>

          {quickActions.length > 0 && (
            <section className="dash-glass rounded-2xl">
              <DashCardHeader icon={Zap} title="Quick actions" />
              <div className="grid grid-cols-2 gap-3 p-4 sm:grid-cols-4">
                {quickActions.map(({ to, icon: Icon, label }) => (
                  <Link
                    key={label}
                    to={to}
                    className="dash-tile flex min-h-[78px] flex-col items-center justify-center gap-2 rounded-xl px-2 py-3 text-center text-[13px] font-semibold leading-4 text-white"
                  >
                    <Icon size={26} strokeWidth={2} aria-hidden="true" />
                    {t(label)}
                  </Link>
                ))}
              </div>
            </section>
          )}

          {!roleHome && (canView("Billing") || canView("IPD")) && dashboardStats && (
            <section className="dash-glass rounded-2xl">
              <DashCardHeader icon={SettingsIcon} title="Operations" />
              <dl className="divide-y divide-white/15 px-5 py-1">
                {canView("IPD") && (
                  <div className="flex items-center justify-between py-2.5">
                    <dt className="text-[17px] text-white">{t("Current admissions")}</dt>
                    <dd className="text-[19px] font-bold text-white tabular-nums">{num.format(stats.admissions?.current || 0)}</dd>
                  </div>
                )}
                {canView("Emergency") && (
                  <div className="flex items-center justify-between py-2.5">
                    <dt className="text-[17px] text-white">{t("Emergency visits today")}</dt>
                    <dd className="text-[19px] font-bold text-white tabular-nums">{num.format(stats.emergency?.today || 0)}</dd>
                  </div>
                )}
                {canView("Billing") && (
                  <>
                    <div className="flex items-center justify-between py-2.5">
                      <dt className="text-[17px] text-white">{t("Collected today")}</dt>
                      <dd className="text-[19px] font-bold text-white tabular-nums">{inr.format(Number(stats.billing?.today_revenue || 0))}</dd>
                    </div>
                    <div className="flex items-center justify-between py-2.5">
                      <dt className="text-[17px] text-white">{t("Invoices paid / total")}</dt>
                      <dd className="text-[19px] font-bold text-white tabular-nums">
                        {num.format(stats.billing?.paid || 0)} / {num.format(stats.billing?.total_invoices || 0)}
                      </dd>
                    </div>
                  </>
                )}
              </dl>
            </section>
          )}
        </div>
      </div>
    </div>
  )
}

export default Home
