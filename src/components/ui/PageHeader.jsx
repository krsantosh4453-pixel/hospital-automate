import { Link } from "react-router-dom"
import { ChevronRight } from "lucide-react"
import { useShellBreadcrumbs } from "../shellBreadcrumbsContext.js"
import { useT } from "./useT.js"
import PageDoctor from "./PageDoctor.jsx"
import hospitalPhoto from "../../assets/hospital-card.svg"
import { usePatient } from "../../assets/context/PatientContext.jsx"

/**
 * Page title block used at the top of every staff and patient page.
 * breadcrumbs: [{ label, to? }] — the last item is the current page. Hidden
 * inside the staff shell when its breadcrumb bar covers the route.
 * Every page title sits in a glassy hero card: the interactive doctor portrait
 * (PageDoctor) on the left, the title, description, meta chips and actions in
 * the middle, and on wide screens a hospital photo card on the right. Pass
 * hideDoctor for places that should stay a plain heading.
 */
function PageHeader({ title, description, breadcrumbs, actions, meta, className = "", hideDoctor = false }) {
  const tr = useT()
  // The staff shell already shows the trail for navigation pages.
  const shellHasTrail = useShellBreadcrumbs()
  const hospitalName = usePatient()?.selectedHospital?.name
  return (
    <header className={`mb-6 ${className}`}>
      {!shellHasTrail && breadcrumbs?.length > 0 && (
        <nav aria-label="Breadcrumb" className="mb-2">
          <ol className="flex flex-wrap items-center gap-1 text-[13px] text-ink-500">
            {breadcrumbs.map((crumb, i) => {
              const last = i === breadcrumbs.length - 1
              return (
                <li key={`${tr(crumb.label)}-${i}`} className="flex items-center gap-1">
                  {crumb.to && !last ? (
                    <Link to={crumb.to} className="rounded hover:text-brand-700 hover:underline">
                      {tr(crumb.label)}
                    </Link>
                  ) : (
                    <span aria-current={last ? "page" : undefined} className={last ? "text-ink-700" : ""}>
                      {tr(crumb.label)}
                    </span>
                  )}
                  {!last && <ChevronRight size={14} className="text-ink-300" aria-hidden="true" />}
                </li>
              )
            })}
          </ol>
        </nav>
      )}
      <div className={hideDoctor ? "flex flex-wrap items-end justify-between gap-x-6 gap-y-3" : "page-hero flex items-stretch gap-4 rounded-3xl p-4 sm:gap-6 sm:p-5"}>
        {!hideDoctor && <PageDoctor title={tr(title)} description={description ? tr(description) : undefined} />}
        <div className="flex min-w-0 flex-1 flex-wrap items-center justify-between gap-x-4 gap-y-3">
          <div className="min-w-0 flex-1 basis-[260px]">
            <h1
              className={
                hideDoctor
                  ? "text-[22px] font-semibold leading-8 tracking-[-0.01em] text-ink-900 sm:text-2xl"
                  : "text-[26px] font-bold leading-tight tracking-[-0.01em] text-white sm:text-[38px]"
              }
            >
              {tr(title)}
            </h1>
            {description && (
              <p className={hideDoctor ? "mt-1 max-w-3xl text-sm leading-6 text-ink-500" : "mt-2 max-w-3xl text-[15px] leading-6 text-white/85 sm:text-[17px]"}>
                {tr(description)}
              </p>
            )}
            {meta && <div className="mt-3 flex flex-wrap items-center gap-2">{meta}</div>}
          </div>
          {actions && <div className={`flex flex-wrap items-center gap-2 ${hideDoctor ? "" : "sm:self-end"}`}>{actions}</div>}
        </div>
        {!hideDoctor && (
          <figure className="page-hero__hospital relative hidden w-[280px] shrink-0 overflow-hidden rounded-2xl lg:block" aria-hidden="true">
            <img src={hospitalPhoto} alt="" className="absolute inset-0 h-full w-full select-none object-cover" draggable="false" />
            <figcaption className="absolute inset-x-0 bottom-0 px-3.5 pb-2.5 pt-8">
              <span className="block text-[10px] font-semibold uppercase tracking-[0.12em] text-white/80">{tr("Hospital")}</span>
              {hospitalName && <span className="block truncate text-[14px] font-semibold text-white">{hospitalName}</span>}
            </figcaption>
          </figure>
        )}
      </div>
    </header>
  )
}

export default PageHeader
