# Web-to-Mobile UI Parity Report

**Date:** 2026-12-11  
**Branch:** `ui/redesign-2026-10-25`  
**Web stack:** React + Vite + Tailwind CSS  
**Mobile stack:** Flutter (Android + iOS)

---

## Summary

The `ui/redesign-2026-10-25` branch introduced several new visual components in the React web app. This report maps each new web component to its Flutter equivalent and records the parity status after the mobile implementation pass.

---

## Component Mapping

### 1. WelcomeBanner (`src/pages/home/DashboardWidgets.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| File | `src/pages/home/DashboardWidgets.jsx` | `lib/features/dashboard/dashboard_panels.dart` |
| Class | `WelcomeBanner` | `WelcomeBanner` |
| Gradient | `.dash-banner` radial+linear teal | `LinearGradient([#0B4F60…#00485B])` |
| Doctor portrait | `banner-doctor.webp` with CSS fade | `ShaderMask` + `Image.asset` |
| Greeting | `t.goodMorning/Afternoon/Evening` | `AppLocalizations.goodMorning/Afternoon/Evening` |
| Name highlight | `text-[#3fd8f2]` cyan | `Color(0xFF3FD8F2)` in `RichText` |
| Subtitle | `today · hospitalName · roleName` | Same join in `Text` |
| **Status** | ✅ web | ✅ **implemented** |

**Wire-up:** `staff_dashboard.dart` — `WelcomeBanner` inserted above the action buttons, `PageHeader` removed from that screen.

---

### 2. DateCalendar (`src/components/patient/DateCalendar.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| File | `src/components/patient/DateCalendar.jsx` | `lib/features/patient/ui/date_calendar.dart` |
| Class | `DateCalendar` | `DateCalendar` |
| Grid | 7-col Monday-first | 7-col Monday-first |
| Working days | `0=Mon…6=Sun` server convention | Same: `(day.weekday - 1) % 7` |
| Min/max clamp | `min`, `max` props | `min`, `max` params |
| Active gradient | `from-[#0f5f57] to-[#0a3f3b]` | `Color(0xFF0F5F57) → Color(0xFF0A3F3B)` |
| Selected cell | teal filled | `AppColors.brand500` fill |
| Today cell | subtle ring | `Color(0x3334D399)` background |
| **Status** | ✅ web | ✅ **implemented** |

**Wire-up:** `book_appointment_screen.dart` — `showDatePicker()` replaced with inline `DateCalendar`.

---

### 3. NAV_EMOJI sidebar labels (`src/components/Sidebar.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| File | `src/components/Sidebar.jsx` | `lib/features/navigation/nav_config.dart` + `sidebar.dart` |
| Mechanism | `NAV_EMOJI` path→emoji map, rendered as `<span>` | `NavItem.emoji` optional field, displayed in `_NavTile` |
| Collapsed rail | — | Lucide icon (scales better on small surfaces) |
| Expanded sidebar | emoji text | `Text(item.emoji!)` 16 px |
| **Status** | ✅ web | ✅ **implemented** |

---

### 4. DashStatTile (`src/pages/home/DashboardWidgets.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| Class | `DashStatTile` | `StatTileGrid` / existing `dashboardTile()` |
| Glassmorphic card | `.dash-glass` | Existing `HmsCard` — partial match |
| **Status** | ✅ web | ⚠️ **partial** — existing tiles provide key metrics; full glassmorphic style is a future phase |

---

### 5. PageDoctor (`src/components/ui/PageDoctor.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| Mechanism | Interactive portrait, mouse-tilt, speech bubble | Mouse interaction not applicable on mobile |
| **Status** | ✅ web | 🚫 **not applicable** — pointer-device-only |

---

### 6. SignInDialog (`src/components/auth/SignInDialog.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| Mechanism | Dialog overlay over current page | Full-screen auth flow |
| **Status** | ✅ web | ✅ **equivalent** — full-screen is better UX on mobile |

---

### 7. BrandMark (`src/components/Sidebar.jsx`)

| Attribute | Web | Mobile |
|-----------|-----|--------|
| File | `src/components/Sidebar.jsx` | `lib/features/navigation/brand_mark.dart` |
| **Status** | ✅ web | ✅ **already implemented** |

---

## Assets

| Asset | Source | Destination |
|-------|--------|-------------|
| `banner-doctor.webp` | `src/assets/home/` | `hospital-automate-mobile/assets/images/` |
| `banner-heart.webp` | `src/assets/home/` | `hospital-automate-mobile/assets/images/` |
| `banner-hospital.webp` | `src/assets/home/` | `hospital-automate-mobile/assets/images/` |

Registered in `pubspec.yaml` under `flutter.assets`.

---

## Parity Matrix

| Feature | Web | Android | iOS | Notes |
|---------|-----|---------|-----|-------|
| WelcomeBanner | ✅ | ✅ | ✅ | Full port |
| DateCalendar | ✅ | ✅ | ✅ | Inline grid replaces native picker |
| NAV_EMOJI | ✅ | ✅ | ✅ | Expanded sidebar; collapsed uses Lucide |
| DashStatTile glassmorphism | ✅ | ⚠️ | ⚠️ | Partial — future phase |
| PageDoctor | ✅ | n/a | n/a | Mouse-only, not portable |
| SignInDialog | ✅ | ✅ | ✅ | Full-screen on mobile (better UX) |
| BrandMark | ✅ | ✅ | ✅ | Previously implemented |
