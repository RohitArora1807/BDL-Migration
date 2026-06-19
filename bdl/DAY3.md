# Day 3 — User Status & Profile Logic

**Status: COMPLETE**
**Date: 2026-06-19**

---

## What Gets Built
- Role system extended: `:user`, `:buyer`, `:seller`, `:buyer_seller`, `:admin`, `:super_admin`, `:inspector`
- Role-gated route groups with `on_mount` hooks
- Role-aware dashboard — different UI per role
- Role-aware navbar — different links per role
- Admin dashboard with portal cards
- User management page — super admin can view and change any user's role
- Buyer application tracking — status-aware dashboard states
- Buyer profile page (`/profile`)

## What Users See
- Login → `/dashboard` → auto-redirects to correct portal based on role
- **Admin / Super Admin** → redirected to `/admin` (card grid: Buyers, Sellers, Properties, User Management)
- **Inspector** → redirected to `/inspector`
- **Buyer / Buyer+Seller** → stats cards + "Browse Properties" CTA
- **Seller** → "Seller portal coming soon" card
- **User (no application)** → "Complete Your Purchase Profile" onboarding CTA
- **User (draft application)** → "Continue Application" button
- **User (pending review)** → review timeline (Submitted → Identity → Financial → Approval)
- **User (rejected)** → rejection card + re-apply link
- Navbar shows role-specific links (Become a Buyer for users, Admin Panel for admins, User Management for super admin)
- Super admin can change any user's role from `/admin/users` and save it instantly

---

## Performance Table

| # | Task | Planned | Delivered |
|---|------|---------|-----------|
| 1 | Role attribute on User resource | `[:buyer, :seller, :admin]` | `[:user, :buyer, :seller, :buyer_seller, :admin, :super_admin, :inspector]` — extended |
| 2 | `LiveAuth` on_mount hooks | `:require_auth`, `:guest_only` | + `:require_admin`, `:require_super_admin`, `:require_inspector`, `:mount_current_user` |
| 3 | Router live_session groups | `:authenticated`, `:guest` | + `:admin`, `:super_admin`, `:inspector`, `:public` |
| 4 | Role-aware dashboard | Redirect only | Full per-role UI: buyer stats, seller placeholder, user onboarding states |
| 5 | Admin portal | Not in Day 3 scope | Card grid — Buyers / Sellers / Properties / User Management |
| 6 | User management page | Not in Day 3 scope | `/admin/users` — view all users, change roles, approve/reject buyer applications |
| 7 | Buyer application status | Not in Day 3 scope | Draft / Pending Review / Rejected states all rendered on dashboard |
| 8 | Buyer profile page | Day 4 scope | `/profile` — view and edit buyer profile (pulled forward) |
| 9 | Role-aware navbar | Not in Day 3 scope | Different nav items per role in `root.html.heex` |

---

## Files Created / Edited

| File | Action |
|---|---|
| `lib/bdl/accounts/user.ex` | Edit — role attribute expanded, `update_role` action added |
| `lib/bdl_web/live_auth.ex` | Edit — added `require_admin`, `require_super_admin`, `require_inspector` hooks |
| `lib/bdl_web/router.ex` | Edit — added `:admin`, `:super_admin`, `:inspector` live_session groups |
| `lib/bdl_web/live/dashboard_live.ex` | Create — full role-aware dashboard with all user states |
| `lib/bdl_web/live/admin/dashboard_live.ex` | Edit — replaced stub with card grid |
| `lib/bdl_web/live/admin/users_live.ex` | Create — user list, role selector, save role, approve/reject applications |
| `lib/bdl_web/live/buyer/profile_live.ex` | Create — buyer profile view + edit form |
| `lib/bdl_web/components/layouts/root.html.heex` | Edit — role-aware navbar links |
| `lib/bdl/accounts/buyer_application.ex` | Create — Ash resource, status state machine |
| `priv/repo/migrations/XXXX_create_buyer_applications.exs` | Create — run successfully |

---

## Checklist

### Role System
- [x] User resource has all 7 roles: `:user`, `:buyer`, `:seller`, `:buyer_seller`, `:admin`, `:super_admin`, `:inspector`
- [x] Default role on registration: `:user`
- [x] `update_role` action on User (super admin only)
- [x] Role stored as atom in DB, validated by Ash constraints

### Auth Hooks
- [x] `:mount_current_user` — loads user, never blocks
- [x] `:require_auth` — redirects to `/login` if unauthenticated
- [x] `:guest_only` — redirects to `/` if already logged in
- [x] `:require_admin` — allows `:admin` and `:super_admin`; others → `/dashboard`
- [x] `:require_super_admin` — allows `:super_admin` only; others → `/dashboard`
- [x] `:require_inspector` — allows `:inspector` and `:super_admin`; others → `/dashboard`

### Dashboard (Role-Aware)
- [x] Admin / Super Admin → `push_navigate` to `/admin`
- [x] Inspector → `push_navigate` to `/inspector`
- [x] Buyer / Buyer+Seller → stats cards + Browse Properties link
- [x] Seller → "coming soon" card
- [x] User (no application) → onboarding CTA with 3-step checklist
- [x] User (draft) → "Continue Application" card
- [x] User (pending review) → 4-step review timeline
- [x] User (rejected) → rejection card + re-apply link

### Admin Portal
- [x] `/admin` — card grid (Buyers, Sellers, Properties, User Management)
- [x] `/admin/users` — full user table with role selector
- [x] Role change: super admin selects new role, Save button enables only on change
- [x] Role change persists to DB via Ash `update_role` action
- [x] Buyer applications tab — approve / reject pending applications
- [x] Flash messages on success / failure

### Navbar
- [x] "Become a Buyer" link shown only for `:user` role
- [x] "Admin Panel" dropdown shown for `:admin` and `:super_admin`
- [x] "User Management" link shown for `:super_admin` only

### Buyer Profile (pulled forward from Day 4)
- [x] `/profile` page loads existing profile or empty form
- [x] Bio, location, budget min/max, preferred property types, website
- [x] `phx-change` keeps form data in sync (no data wipe on toggle)
- [x] Saves via Ash create (new) or update (existing)
- [x] Field-level error display

---

## Known Issues Fixed During Day 3

| Bug | Fix |
|---|---|
| Super admin role change silently failing | `phx-change` on standalone select sends `"value"` key, not `"name"` attribute key — handler updated to read `params["value"]` |
| Profile data wiped on property type toggle | Added `phx-change="change_profile"` to form to keep `@form` assign in sync with unsaved input |

---

## Intentionally Skipped

- Seller profile page — Day 5
- Buyer profile photo upload — backlog
- Role change audit log — backlog
- Email notification on role change — backlog

---

## Day 4 Prerequisite Checklist

Before starting Day 4, confirm:
- [ ] `/dashboard` loads for all role types without error
- [ ] Admin redirected to `/admin` on login
- [ ] Inspector redirected to `/inspector` on login
- [ ] Super admin can change a user's role and it persists after page refresh
- [ ] `/profile` saves and reloads correctly
- [ ] `mix phx.server` starts clean with no warnings
