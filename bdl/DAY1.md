# Day 1 — Project Setup, Schema & Homepage

**Status: COMPLETE**
**Date: 2026-06-17**

---

## What Was Built

### Project Structure
- [x] Phoenix + Ash + AshPostgres project scaffolded
- [x] 3 Ash domains: `Bdl.Accounts`, `Bdl.Properties`, `Bdl.Auctions`
- [x] All domains registered in `config.exs` via `ash_domains:`
- [x] Oban configured for background jobs (queue: `auctions`)

### Database Schema (migrations run)
- [x] `users` — integer PK (bigserial), name, email, role, phone, avatar_url
- [x] `buyer_profiles` — uuid PK, user_id FK, budget_min/max, preferred_locations, financing_type
- [x] `seller_profiles` — uuid PK, user_id FK, bio, verified_at
- [x] `properties` — uuid PK, title, address, price, status, bedrooms, bathrooms, sqft, description, images
- [x] `property_messages` — uuid PK, lead capture (full_name, email, phone, property_type, additional_info)
- [x] `homepage_content` — uuid PK, section, title, body, display_order
- [x] `property_sales` — uuid PK, property_id FK, sale_type (flex/traditional), status, start/end times
- [x] `bid_attempts` — uuid PK, property_sale_id FK, buyer_id FK, amount, status
- [x] `bid_events` — uuid PK, bid_attempt_id FK, event_type, occurred_at
- [x] `flex_bids` — uuid PK, property_sale_id FK, buyer_id FK, amount, expires_at

### Ash Resources (skeletons — no attributes/policies yet)
- [x] `Bdl.Accounts.User` — stub, `defaults [:read, :destroy]`
- [x] `Bdl.Accounts.BuyerProfile` — stub
- [x] `Bdl.Accounts.SellerProfile` — stub
- [x] `Bdl.Accounts.Tokens` — plain module (JWT, not an Ash resource)
- [x] `Bdl.Properties.Property` — stub
- [x] `Bdl.Properties.PropertyMessage` — stub
- [x] `Bdl.Properties.Favourite` — stub
- [x] `Bdl.Properties.HomepageContent` — stub
- [x] `Bdl.Auctions.PropertySale` — stub
- [x] `Bdl.Auctions.BidAttempt` — stub
- [x] `Bdl.Auctions.BidEvent` — stub
- [x] `Bdl.Auctions.FlexBid` — stub

### Frontend
- [x] Homepage (`BdlWeb.HomeLive`) matches legacy BidLightning React design
- [x] White navbar with BDL logo
- [x] Hero with background image + typewriter animation (JS hook, 80ms type / 50ms delete)
- [x] Properties section — underline tabs (Active / Flex Bid / Traditional / Sold)
- [x] BidLightning Framework accordion (single parent toggle)
- [x] List Property — mobile bottom sheet + desktop inline form
- [x] Mobile bottom nav (Home / Property / Dashboard / Zeus)
- [x] Logger timing: `[HomeLive] mounted in Xms` visible in terminal
- [x] Flash/notification component: `<Layouts.flash_group flash={@flash} />`
- [x] CSS: slide-up animation, smooth scroll, BDL brand tokens
- [x] Title suffix changed to `" · Bid Lightning"`
- [x] Images: `hero.png`, `hero1.png`, `bdl_logo.png`, `bdl_logo_white.png` in `priv/static/images/`

### Router
- [x] `GET /` → `HomeLive`
- [x] `GET /login` → `Auth.LoginLive` (stub)
- [x] `GET /register` → `Auth.RegisterLive` (stub)

---

## Known Issues (Fix on Relevant Day)

| Issue | Fix On |
|---|---|
| `PageController` + `PageHtml` are dead code | Delete now or Day 2 |
| `Layouts.app/1` still has Phoenix demo navbar | Day 2 (auth layout) |
| `AuctionChannel` declared but no `UserSocket` in `endpoint.ex` | Day 24 |
| Router has no `live_session` auth groups | Day 2 — must add before auth |
| `user.ex` uses integer PK, all others use UUID | Sunk cost — document FK types carefully |
| `BidEvent` has no append-only constraint | Day 9 — add `updates_allowed? false` |

---

## Intentionally Skipped

- **Proxy bidding** — no tables, no code. Implement in last phase.
- Resource attributes/relationships — all resources are skeletons. Filled in on their implementation day.
- Ash policies/authorizers — not added to skeletons. Added per resource on implementation day.
- `AshPhoenix.Form` — not wired yet. Day 5 for property forms, Day 7+ for bidding forms.

---

## Future Improvements (Backlog)

These are not bugs — they are improvements to make once core features are working.

### Code Quality
- [ ] Replace manual `validate_form/1` in `HomeLive` with `AshPhoenix.Form.for_create(Bdl.Properties.PropertyMessage, :create)` — Day 5
- [ ] Add `timestamps()` to all Ash resources (currently in migrations but not resource definitions)
- [ ] Add `on_mount` auth hook module `BdlWeb.LiveAuth` — Day 2
- [ ] Wire `HomepageContent` resource to `HomeLive` instead of hardcoded assigns — Day 5 or Day 6
- [ ] Delete `page_controller.ex` and `page_html.ex` dead code

### Security
- [ ] Add `live_session :authenticated` groups to router — Day 2
- [ ] Add CSP/CORS headers to `endpoint.ex` — before production
- [ ] Add rate limiting to auth routes — Day 2
- [ ] Add `AshAuthentication` or JWT policy to protect Ash resources

### Performance
- [ ] Add `async: true` to LiveView `mount` once DB calls are added
- [ ] Add DB indexes — `properties.status`, `property_sales.status`, `bid_events.bid_attempt_id`
- [ ] Cache `HomepageContent` in ETS or process state — Day 6

### Testing
- [ ] Add `ExUnit` tests for `Bdl.Accounts` domain actions — Day 2
- [ ] Add `Wallaby` or `PhoenixTest` for `HomeLive` integration test
- [ ] Test Oban workers with `Oban.Testing` module

### Real-time
- [ ] Create `UserSocket` + register `AuctionChannel` in `endpoint.ex` — Day 24
- [ ] Add Phoenix Presence for live bidder counts — Day 24

---

## Day 2 Prerequisite Checklist

Before starting Day 2, confirm:
- [ ] `mix phx.server` starts without errors
- [ ] Homepage loads at `localhost:4000`
- [ ] Typewriter effect cycles through all 4 words
- [ ] Logger prints `[HomeLive] mounted in Xms`
- [ ] All migrations ran: `mix ecto.migrate` exits 0
- [ ] Add `live_session` blocks to router (do this first on Day 2)
