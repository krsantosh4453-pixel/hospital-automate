import { useEffect } from "react"
import { NavLink, useLocation } from "react-router-dom"
import { LogIn, PanelLeftClose, X } from "lucide-react"
import { useAuth } from "../assets/context/AuthContext.jsx"
import { useSidebar } from "../assets/context/SidebarContext.jsx"
import { useRole } from "../assets/context/RoleContext.jsx"
import { useLanguage } from "../assets/context/LanguageContext.jsx"
import { guestStaffNav, visibleStaffNav } from "../config/navigation.js"
import { SignInLink } from "./auth/SignInDialog.jsx"

export function BrandMark({ compact = false, inverted = true, large = false }) {
  const { t } = useLanguage()
  const tileSize = large ? "h-[54px] w-[54px] rounded-2xl" : "h-9 w-9 rounded-xl"
  return (
    <div className="flex items-center gap-2.5">
      <span
        className={`flex shrink-0 items-center justify-center ${tileSize} ${inverted ? "bg-gradient-to-b from-[#1aa3a8] to-[#0b6f74] shadow-[0_4px_12px_-4px_rgb(0_0_0/0.5)] ring-1 ring-white/30" : "bg-brand-600"}`}
        aria-hidden="true"
      >
        {/* HMS mark: a cross formed by two rounded bars with a pulse notch */}
        <svg viewBox="0 0 24 24" className={large ? "h-8 w-8" : "h-5 w-5"} fill="none">
          <rect x="9.25" y="3" width="5.5" height="18" rx="2.2" fill={inverted ? "#7ec4ca" : "#ffffff"} />
          <rect x="3" y="9.25" width="18" height="5.5" rx="2.2" fill={inverted ? "#d6eeef" : "#d6eeef"} />
          <path d="M6.5 12h3l1.2-2.2 2 4.4 1.3-2.2h3.5" stroke={inverted ? "#0b272d" : "#186d79"} strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
      </span>
      {!compact && (
        <span className="min-w-0 leading-tight">
          <span className={`block text-[15px] font-semibold tracking-tight ${inverted ? "text-white" : "text-ink-900"}`}>{t("HMS")}</span>
          <span className={`block text-[11px] ${inverted ? "text-brand-200/70" : "text-ink-500"}`}>{t("Hospital Management")}</span>
        </span>
      )}
    </div>
  )
}

/*
 * Each module gets a colourful 3D-style icon (emoji), so the rail reads like
 * the reference design. Routes without an entry fall back to the line icon.
 */
const NAV_EMOJI = {
  "/": "🏠",
  "/patients": "🧑‍🤝‍🧑",
  "/appointments": "📅",
  "/queue": "🎫",
  "/consultation": "👨‍⚕️",
  "/prescription": "📄",
  "/nurses": "❤️",
  "/ipd": "🛏️",
  "/emergency": "🚑",
  "/ai-scribe": "✨",
  "/laboratory": "🧪",
  "/radiology": "🩻",
  "/pharmacy": "💊",
  "/compounter": "💉",
  "/blood-bank": "🩸",
  "/billing": "🧾",
  "/inventory": "📦",
  "/services": "🏥",
  "/reports": "📊",
  "/doctors": "🧑‍⚕️",
  "/admin": "🗂️",
  "/admin/users": "👤",
  "/admin/roles": "🛡️",
  "/admin/hospitals": "🏨",
  "/admin/departments": "🏢",
  "/admin/nurse-duty": "🗓️",
  "/admin/permissions": "🔑",
  "/admin/audit": "📜",
  "/emergency-access": "🚨",
  "/admin/security": "🔒",
  "/settings": "⚙️",
}
const EMOJI_SHADOW = { filter: "drop-shadow(0 3px 4px rgb(0 0 0 / 0.35))" }

function NavIcon({ item, collapsed }) {
  const emoji = NAV_EMOJI[item.to]
  if (!emoji) {
    const Icon = item.icon
    return <Icon size={collapsed ? 26 : 20} className="shrink-0 text-white" aria-hidden="true" />
  }
  return (
    <span
      className={`shrink-0 leading-none transition-transform group-hover:scale-110 ${collapsed ? "text-[30px]" : "text-[20px]"}`}
      style={EMOJI_SHADOW}
      aria-hidden="true"
    >
      {emoji}
    </span>
  )
}

/** Green gradient of the staff sidebar, shared with the patient portal. */
export const SIDEBAR_SURFACE = "bg-gradient-to-b from-[#00636a] via-[#005a5f] to-[#004a4f]"

export const ACTIVE_TILE =
  "bg-gradient-to-b from-[#1b9097] to-[#0c6b71] text-white shadow-[0_8px_20px_-8px_rgb(0_0_0/0.55),0_0_14px_rgb(64_214_220/0.25),inset_0_1px_0_rgb(255_255_255/0.3)] ring-1 ring-[#5fd3d8]/60"

function NavItems({ groups, collapsed, t, onNavigate }) {
  return (
    <nav aria-label={t("Main")} className={`flex-1 overflow-y-auto py-3 scrollbar-thin ${collapsed ? "px-2" : "px-3"} [scrollbar-color:rgb(255_255_255/0.15)_transparent]`}>
      {groups.map((group, gi) => (
        <div key={group.id} className={gi > 0 ? (collapsed ? "mt-1" : "mt-4") : ""}>
          {!collapsed && group.id !== "overview" && (
            <p className="mb-1.5 px-3 text-[11px] font-semibold uppercase tracking-[0.08em] text-brand-100/60">
              {t(group.label)}
            </p>
          )}
          <ul className={collapsed ? "space-y-1" : "space-y-0.5"}>
            {group.items.map((item) => {
              return (
                <li key={item.to}>
                  <NavLink
                    to={item.to}
                    end={item.end}
                    onClick={onNavigate}
                    title={collapsed ? t(item.label) : undefined}
                    className={({ isActive }) =>
                      `group relative flex items-center gap-3 rounded-xl text-[13.5px] font-medium transition-all ${
                        collapsed ? "mx-auto h-[54px] w-[62px] justify-center rounded-2xl px-0" : "px-3 py-2"
                      } ${isActive ? ACTIVE_TILE : "text-white/85 hover:bg-white/10 hover:text-white"}`
                    }
                  >
                    {() => (
                      <>
                        <NavIcon item={item} collapsed={collapsed} />
                        {collapsed ? <span className="sr-only">{t(item.label)}</span> : <span className="truncate">{t(item.label)}</span>}
                      </>
                    )}
                  </NavLink>
                </li>
              )
            })}
          </ul>
        </div>
      ))}
    </nav>
  )
}

function GuestFooter({ collapsed }) {
  const { t } = useLanguage()
  return (
    <div className={collapsed ? "flex justify-center py-4" : "border-t border-white/10 px-4 py-3"}>
      <SignInLink
        to="/staff-login"
        title={collapsed ? t("Sign in") : undefined}
        className="flex items-center gap-2 rounded-lg px-2 py-1.5 text-xs font-medium text-white/85 hover:bg-white/[0.05] hover:text-white"
      >
        <LogIn size={collapsed ? 24 : 15} aria-hidden="true" />
        {collapsed ? <span className="sr-only">{t("Sign in")}</span> : <span>{t("Not signed in · Sign in")}</span>}
      </SignInLink>
    </div>
  )
}

function RoleFooter({ collapsed, activeRoleName, activeRole, isGuest }) {
  const { t } = useLanguage()
  if (isGuest) return <GuestFooter collapsed={collapsed} />
  const roleName = t(activeRoleName)
  if (collapsed) {
    return (
      <div className="flex justify-center border-t border-white/10 py-3" title={t("Role: {name}", { name: roleName })}>
        <span className="h-2 w-2 rounded-full bg-green-500" aria-hidden="true" />
        <span className="sr-only">{t("Role: {name}", { name: roleName })}</span>
      </div>
    )
  }
  return (
    <div className="border-t border-white/10 px-4 py-3">
      <p className="flex items-center gap-2 text-xs font-medium text-white/85">
        <span className="h-1.5 w-1.5 rounded-full bg-green-500" aria-hidden="true" />
        <span className="truncate">{t("Signed in as {name}", { name: roleName })}</span>
      </p>
      {activeRole?.description && <p className="mt-0.5 truncate pl-3.5 text-[11px] text-white/60">{t(activeRole.description)}</p>}
    </div>
  )
}

function Sidebar() {
  const location = useLocation()
  const { isSidebarOpen, toggleSidebar, isMobileOpen, closeMobile } = useSidebar()
  const { canView, activeRole, activeRoleName } = useRole()
  const { isStaff } = useAuth()
  const { t } = useLanguage()
  // Visitors see the full menu; each page asks them to sign in.
  const groups = isStaff ? visibleStaffNav(canView, activeRoleName) : guestStaffNav()
  const collapsed = !isSidebarOpen

  // Close the mobile drawer whenever the route changes.
  useEffect(() => {
    closeMobile()
  }, [location.pathname, closeMobile])

  // Escape closes the mobile drawer.
  useEffect(() => {
    if (!isMobileOpen) return undefined
    const onKey = (e) => e.key === "Escape" && closeMobile()
    document.addEventListener("keydown", onKey)
    return () => document.removeEventListener("keydown", onKey)
  }, [isMobileOpen, closeMobile])

  return (
    <>
      {/* Desktop: full sidebar or icon rail */}
      <aside
        className={`fixed inset-y-0 left-0 z-30 hidden flex-col ${SIDEBAR_SURFACE} border-r border-[#2a8f95]/50 shadow-[4px_0_24px_-12px_rgb(0_0_0/0.5)] transition-[width] duration-200 lg:flex ${
          collapsed ? "w-24" : "w-[13.5rem]"
        }`}
      >
        <div className={`flex items-center ${collapsed ? "justify-center pb-2 pt-4" : "h-16 justify-between border-b border-white/10 px-4"}`}>
          {collapsed ? (
            // In the rail the logo itself opens the sidebar, as in the reference design.
            <button
              type="button"
              onClick={toggleSidebar}
              className="rounded-2xl transition-transform hover:scale-105"
              aria-label={t("Expand sidebar")}
              title={t("Expand sidebar")}
            >
              <BrandMark compact large />
            </button>
          ) : (
            <BrandMark />
          )}
          {!collapsed && (
            <button
              type="button"
              onClick={toggleSidebar}
              className="rounded-lg p-1.5 text-white/75 hover:bg-white/10 hover:text-white"
              aria-label={t("Collapse sidebar")}
              title={t("Collapse sidebar")}
            >
              <PanelLeftClose size={18} aria-hidden="true" />
            </button>
          )}
        </div>
        <NavItems groups={groups} collapsed={collapsed} t={t} />
        <RoleFooter collapsed={collapsed} activeRoleName={activeRoleName} activeRole={activeRole} isGuest={!isStaff} />
      </aside>

      {/* Mobile / tablet: off-canvas drawer */}
      {isMobileOpen && (
        <div className="fixed inset-0 z-50 lg:hidden" role="dialog" aria-modal="true" aria-label={t("Navigation")}>
          <div className="absolute inset-0 bg-ink-950/50 animate-fade-in" onClick={closeMobile} aria-hidden="true" />
          <aside className={`absolute inset-y-0 left-0 flex w-[min(18rem,85vw)] flex-col ${SIDEBAR_SURFACE} shadow-2xl animate-fade-in`}>
            <div className="flex h-16 items-center justify-between border-b border-white/10 px-4">
              <BrandMark />
              <button
                type="button"
                onClick={closeMobile}
                className="rounded-lg p-2 text-white/80 hover:bg-white/10 hover:text-white"
                aria-label={t("Close navigation")}
              >
                <X size={20} aria-hidden="true" />
              </button>
            </div>
            <NavItems groups={groups} collapsed={false} t={t} onNavigate={closeMobile} />
            <RoleFooter collapsed={false} activeRoleName={activeRoleName} activeRole={activeRole} isGuest={!isStaff} />
          </aside>
        </div>
      )}
    </>
  )
}

export default Sidebar
