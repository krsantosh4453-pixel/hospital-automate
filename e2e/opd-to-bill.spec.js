import { expect, test } from "@playwright/test"
import { hospitalToday, pickPatient, signInAs, uniqueName } from "./helpers.js"

// One OPD patient through the browser, each step by its own role:
// front desk books and issues the token, the doctor sees the patient,
// billing raises the bill and takes full payment.
test.describe.configure({ mode: "serial" })

const patient = uniqueName("E2E Patient")
// The demo doctors work Mon-Sat, but this walk books for today, on any day of
// the week (it failed every Sunday). Its own doctor gets a daily rota first;
// Dr Asha Mehta keeps Mon-Sat for the day-off test (BUG-003).
const DOCTOR = "Dr Rohan Verma"
const DOCTOR_LOGIN = "demo.doctor2"

test("the hospital admin puts this walk's doctor on a daily rota", async ({ page }) => {
  await signInAs(page, "demo.admin")
  const csrf = (await (await page.request.get("/api/auth/csrf/")).json()).csrfToken
  const listed = await (await page.request.get("/api/doctors/")).json()
  const doctor = (listed.results ?? listed).find((d) => d.name === DOCTOR)
  expect(doctor, `${DOCTOR} in the demo hospital`).toBeTruthy()
  const updated = await page.request.patch(`/api/doctors/${doctor.id}/`, {
    headers: { "X-CSRFToken": csrf },
    data: { availability: "Daily 09:00-17:00" },
  })
  expect(updated.status()).toBe(200)
  expect((await updated.json()).availability).toBe("Daily 09:00-17:00")
})

test("front desk books an appointment", async ({ page }) => {
  await signInAs(page, "demo.desk.main")
  await page.goto("/appointments")

  await page.getByRole("button", { name: "New appointment" }).first().click()
  const form = page.getByRole("dialog")
  await form.getByLabel("Patient name").fill(patient)
  await form.getByLabel("Mobile number").fill("9000004" + String(Date.now()).slice(-3))
  await form.getByLabel("Village / locality").fill("Test Nagar")
  await form.locator("select").selectOption({ label: DOCTOR })
  await form.getByLabel("Date").fill(hospitalToday())
  await form.getByLabel("Time").fill("11:30")
  await form.getByLabel("Reason for visit").fill("Fever")
  await form.getByRole("button", { name: "Book appointment" }).click()

  await expect(form).toBeHidden()
  const row = page.getByRole("row", { name: new RegExp(patient) })
  await expect(row).toBeVisible()
  await expect(row.getByText("Scheduled")).toBeVisible()
})

test("front desk issues the queue token", async ({ page }) => {
  await signInAs(page, "demo.desk.main")
  await page.goto("/queue")

  // The desk chooses which booked appointment checks in (IssueTokenDialog).
  await page.getByRole("button", { name: /^Issue token/ }).click()
  const dialog = page.getByRole("dialog", { name: "Check in a booked appointment" })
  await dialog.getByLabel(new RegExp(patient)).check()
  await dialog.getByRole("button", { name: `Issue token for ${patient}` }).click()
  await expect(page.getByText(new RegExp(`Token #\\d+ generated for ${patient}`))).toBeVisible()

  const row = page.getByRole("row", { name: new RegExp(patient) })
  await expect(row).toBeVisible()
  await expect(row.getByText("Waiting")).toBeVisible()
})

test("doctor calls, sees and completes the patient", async ({ page }) => {
  await signInAs(page, DOCTOR_LOGIN)
  await page.goto("/queue")

  const row = page.getByRole("row", { name: new RegExp(patient) })
  await row.getByRole("button", { name: "Call" }).click()
  await row.getByRole("button", { name: "Start consultation" }).click()
  await expect(row.getByText("In Consultation")).toBeVisible()
  await row.getByRole("button", { name: "Complete" }).click()
  await expect(row.getByText("Completed")).toBeVisible()
})

async function billAndPayInFull(page, username) {
  await signInAs(page, username)
  await page.goto("/billing")

  await page.getByRole("button", { name: "Create invoice" }).click()
  // Chosen by search and kept by id, never matched by typed name (RL-03).
  await pickPatient(page, patient)
  // B-1: the consultation is billed automatically when the visit is
  // completed; the form no longer takes a typed consultation charge.
  await page.getByPlaceholder("Other Charges ₹").fill("300")
  await page.getByPlaceholder("Pharmacy / Medicines ₹").fill("25")
  await page.locator("input[name=paid]").fill("325")
  await page.locator("select[name=payment]").selectOption("Cash")
  await page.getByRole("button", { name: "Generate Bill" }).click()

  const row = page.getByRole("row", { name: new RegExp(patient) })
  await expect(row).toBeVisible()
  await expect(row.getByText("Paid", { exact: true })).toBeVisible()
}

test("billing staff raise the bill and take full payment", async ({ page }) => {
  await billAndPayInFull(page, "demo.billing")
})
