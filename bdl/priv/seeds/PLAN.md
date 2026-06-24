# Property Lifecycle Plan
# Days 7–9 Reference — DO NOT DELETE

---

## Full Flow

### Seller Side (multi-step form — Day 7)

```
Step 1:  Basic info           title, property_type, address, city, state, zip, price
Step 2:  Property details     bedrooms, bathrooms, sqft, year_built, lot_size,
                              interior_features, exterior_features, community_features
Step 3:  Bidding config       listing_type (active_auction | flex_bid | traditional),
                              starting_bid, reserve_price, bid_increment,
                              bidding_duration_days, allowed_bidding_types
Step 4:  Inspection schedule  available_from, available_to, time_window (morning | afternoon | full_day),
                              blackout_dates, inspector_notes
Step 5:  Documents            deed_document_url, tax_bill_document_url, mortgage_statement_url
Step 6:  Review & submit      seller reviews all steps → submits
→ Status: :pending_review
```

### Admin Side (Days 8–9)

```
Admin reviews submission from /admin/properties
→ Assigns inspector, picks slot from seller's availability window
→ Notification sent to seller confirming inspection date/time
→ Status: :inspection_scheduled

Inspector completes inspection (see Inspector Side below)
→ Status: :inspection_completed

Admin publishes from /admin/properties
→ Optionally enters matterport_id (for 3D virtual tour — nullable, not required)
→ Sets bidding_start_at
→ Status: :active

Admin can toggle is_featured on/off anytime after publish
→ Featured properties (is_featured: true + status: :active) appear on homepage
```

### Inspector Side (existing /inspector portal — Day 8)

```
Inspector logs into /inspector
→ Sees list of assigned properties with confirmed inspection date/time
→ On inspection day: uploads photos + fills inspection report
  - hvac, plumbing, structural, cosmetic severity + issue count + cost estimate
  - total_repair_estimate
  - inspector_notes
→ Marks inspection complete
→ Status: :inspection_completed
```

---

## Property Resource Fields (Days 7–9)

### Card fields (fetched for homepage — public)
- id, title, address, city, state, zip
- price, starting_bid, current_bid, bid_count
- bedrooms, bathrooms, sqft
- main_image_url, listing_type, status
- is_featured, days_remaining, matterport_id

### Detail fields (fetched for property detail page — public)
- everything above +
- image_urls (array), description, year_built, lot_size
- reserve_price, bid_increment, bidding_start_at, bidding_end_at
- bidding_duration_days, allowed_bidding_types
- interior_features (map), exterior_features (map), community_features (map)
- other_amenities (array)
- hoa_fee, hoa_includes (array)
- monthly_breakdown (map)
- lightning_score (map)
- inspection_summary (map)
- title_summary (map)
- bidding_terms (map)

### Sensitive fields (public?: false — never exposed to homepage or listings)
- deed_document_url
- tax_bill_document_url
- mortgage_statement_url
- reserve_price (debatable — hide until bidding closes)
- seller_id

---

## Status Flow

```
:draft            → seller filling form
:pending_review   → seller submitted, waiting for admin
:inspection_scheduled  → admin assigned inspector
:inspection_completed  → inspector done, waiting for admin to publish
:active           → live on site, bidding open
:sold             → bidding closed, sold
:archived         → removed from listings
```

---

## Featured Property Logic

- `is_featured` boolean, default false, set by admin after publish
- Homepage query: `filter(status: :active, is_featured: true) |> limit(6)`
- Uses `select` to fetch only card fields — sensitive fields never leave DB
- Admin can toggle is_featured on/off anytime without re-publishing
- Matterport 3D tour: if `matterport_id` is present, show "3D Tour" badge on card and button on detail page

---

## Seed Data Files

- `priv/seeds/properties.json`          — 5 sample properties for homepage (used today)
- `priv/seeds/property_details_sample.json`  — full property shape reference for detail page

---

## Notes

- Inspector photos become the listing images (no seller photo upload step)
- All images stored in S3, URLs saved to DB
- Matterport ID is optional — not all properties will have 3D tours
- Lightning Score is calculated by admin/system — not seller-entered
- `days_remaining` is computed from `bidding_end_at - now()`, not stored
