import { useState } from "react"
import { Mail } from "lucide-react"
import api from "../../services/api.js"
import { Alert, Button, Field, Input } from "../ui"
import { useLanguage } from "../../assets/context/LanguageContext.jsx"

/**
 * Front desk / Admin: e-mail a desk-registered patient a link to set their
 * patient-portal password (POST patients/{id}/portal-invite/). Confirm the
 * patient's identity and e-mail address in person first; the link goes only
 * to that address.
 */
function PortalInviteCard({ patientId, hospitalId }) {
  const { t } = useLanguage()
  const [email, setEmail] = useState("")
  const [sending, setSending] = useState(false)
  const [result, setResult] = useState(null)

  const send = async (e) => {
    e.preventDefault()
    setResult(null)
    setSending(true)
    try {
      const data = await api.portalInvite.send(patientId, hospitalId, email.trim())
      setResult({ tone: data.emailed ? "success" : "warning", text: data.message })
    } catch (err) {
      setResult({ tone: "danger", text: err.message || "The invitation was not sent." })
    } finally {
      setSending(false)
    }
  }

  return (
    <form onSubmit={send} className="space-y-3 rounded-xl border border-line p-4" aria-label={t("Patient portal access")}>
      <div>
        <p className="text-sm font-semibold text-ink-900">{t("Patient portal access")}</p>
        <p className="text-[13px] text-ink-500">
          {t("Confirm the patient's identity and email address in person. The link to set a password goes only to this email.")}
        </p>
      </div>
      <Field label="Patient's email" required>
        <Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} autoComplete="off" />
      </Field>
      {result && <Alert tone={result.tone}>{result.text}</Alert>}
      <Button type="submit" variant="secondary" icon={Mail} loading={sending} disabled={!email.trim()}>
        {t("Send portal invitation")}
      </Button>
    </form>
  )
}

export default PortalInviteCard
