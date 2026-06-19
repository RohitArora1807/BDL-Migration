# Day 2 — Login & Registration

**Status: COMPLETE**
**Date: 2026-06-18**

---

## What Gets Built
- User registration (first name, last name, email, phone, password, role)
- User login with JWT token
- Password hashing with Bcrypt
- JWT generation + verification via Joken
- Protected route guard (`live_session` + `on_mount`)
- Login + Register UI matching legacy BidLightning design exactly

## What Users See
- `/login` — login form with tab switcher (Login / Sign Up)
- `/register` — register form (or tab switch on same page)
- After login → redirect to `/dashboard` (stub)
- After register → email verification step (6-digit code) → auto login
- Visiting protected page without login → redirect to `/login`

---

## Design Reference (from bdl_fe)

### Page Layout
- Full-height dark gradient background: `from-[#181F27] via-[#303E4E] to-[#181F27]`
- Desktop: 2-column grid — branding left, white form card right
- Mobile: single column, white card only, branding below form
- Back to home button: top-left, white text, links to `/`

### Form Card
- Background: white
- Border: `border-2 border-[#FFD20A]` (yellow border)
- Shadow: `shadow-2xl`
- Padding: `p-8`
- Border radius: `rounded-lg`

### Tab Switcher (Login / Sign Up)
- Container: `bg-[#F2F1ED]` cream, `rounded-full`, `p-1.5`
- Active tab: `bg-[#FFD20A]` yellow, `text-[#181F27]`, `font-bold`
- Inactive tab: transparent, `text-[#303E4E]`
- Both: `rounded-full`, `py-2.5`, `text-xs`, `transition-colors`

### Input Fields
- Label: `text-xs font-semibold text-[#303E4E]`
- Border: `border-2 border-[#CDD8E6]`
- Error border: `border-2 border-red-500`
- Focus/hover: border changes to `#FFD20A`
- Padding: `px-4 py-3`, `rounded-lg`
- Placeholder: `placeholder-gray-400`

### Primary Button
- `bg-[#FFD20A]` yellow, `text-black`, `font-bold`
- Hover: `bg-[#E6BD09]`
- `w-full`, `py-3`, `rounded-lg`, `text-sm`

### Branding Section (Desktop Left)
- Logo: `bdl_logo_white.png`
- Tagline: "Your trusted partner in real estate excellence" — `text-[#CDD8E6]`
- 3 feature cards: Secure Bidding / Fast Process / Expert Support
- Icon bg: `bg-[#FFD20A]` yellow circle, SVG icons in white
- Title: Playfair Display serif, white
- Description: `text-[#CDD8E6]`

### Login Form Fields
1. Email Address — `type="email"`, placeholder `"your@email.com"`
2. Password — `type="password"`, placeholder `"Enter your password"`
3. Remember Me checkbox — `accent-[#FFD20A]`
4. Forgot password? link

### Register Form Fields
1. First Name — `type="text"`, placeholder `"John"`
2. Last Name — `type="text"`, placeholder `"Doe"`
3. Email Address — `type="text"`, placeholder `"your@email.com"`
4. Phone Number — tel input, placeholder `"+1 (555) 000-0000"`
5. Password — with real-time requirements checklist
6. Confirm Password
7. Terms checkbox — "I agree to Terms of Service and Privacy Policy"

### Password Requirements (real-time)
- At least 8 characters
- One uppercase letter
- One lowercase letter
- One number
- One special character (`!@#$%^&*`)
- ✓ green when met, gray when not

---

## Implementation Plan

### Step 1 — Migration (update users table)
Add missing columns to existing `users` table:
```
first_name :string
last_name  :string
phone      :string
password_hash :string
```

### Step 2 — Update `Bdl.Accounts.User` Resource (Pure Ash)
```elixir
attributes do
  integer_primary_key :id
  attribute :first_name, :string, allow_nil?: false
  attribute :last_name, :string, allow_nil?: false
  attribute :email, :string, allow_nil?: false
  attribute :password_hash, :string, allow_nil?: true, sensitive?: true
  attribute :phone, :string
  attribute :role, :atom, constraints: [one_of: [:buyer, :seller, :admin]], default: :buyer
  attribute :avatar_url, :string
  timestamps()
end

actions do
  defaults [:read, :destroy]

  create :register do
    accept [:first_name, :last_name, :email, :phone, :role]
    argument :password, :string, allow_nil?: false, sensitive?: true
    change fn changeset, _ ->
      password = Ash.Changeset.get_argument(changeset, :password)
      Ash.Changeset.change_attribute(changeset, :password_hash, Bcrypt.hash_pwd_salt(password))
    end
  end

  read :get_by_email do
    argument :email, :string, allow_nil?: false
    filter expr(email == ^arg(:email))
    get? true
  end
end
```

### Step 3 — `Bdl.Accounts.Tokens` (Joken JWT)
```elixir
# Plain module — NOT an Ash resource
defmodule Bdl.Accounts.Tokens do
  use Joken.Config

  @secret System.get_env("SECRET_KEY_BASE") || "dev_secret_key_base_min_64_chars_long_xxx"
  @exp_seconds 7 * 24 * 60 * 60  # 7 days

  def generate(user) do
    claims = %{
      "sub" => user.id,
      "role" => to_string(user.role),
      "exp" => System.os_time(:second) + @exp_seconds
    }
    Joken.encode_and_sign(claims, Joken.Signer.create("HS256", @secret))
  end

  def verify(token) do
    Joken.verify_and_validate(token, Joken.Signer.create("HS256", @secret))
  end
end
```

### Step 4 — `Bdl.Accounts` Domain — Auth Functions
```elixir
# Domain-level authenticate — uses Ash.read then Bcrypt verify
def authenticate(email, password) do
  case Ash.get(User, [email: email], action: :get_by_email) do
    {:ok, user} ->
      if Bcrypt.verify_pass(password, user.password_hash) do
        {:ok, user}
      else
        {:error, :invalid_credentials}
      end
    _ ->
      Bcrypt.no_user_verify()
      {:error, :invalid_credentials}
  end
end
```

### Step 5 — `BdlWeb.Plugs.Auth`
```elixir
# Reads JWT from cookie → assigns current_user to conn
def call(conn, _opts) do
  with token when not is_nil(token) <- get_session(conn, :token),
       {:ok, claims} <- Bdl.Accounts.Tokens.verify(token),
       {:ok, user} <- Ash.get(Bdl.Accounts.User, claims["sub"]) do
    assign(conn, :current_user, user)
  else
    _ -> assign(conn, :current_user, nil)
  end
end
```

### Step 6 — `BdlWeb.LiveAuth` (on_mount hook)
```elixir
defmodule BdlWeb.LiveAuth do
  def on_mount(:require_auth, _params, session, socket) do
    case session["token"] && Bdl.Accounts.Tokens.verify(session["token"]) do
      {:ok, claims} ->
        {:ok, user} = Ash.get(Bdl.Accounts.User, claims["sub"])
        {:cont, assign(socket, :current_user, user)}
      _ ->
        {:halt, redirect(socket, to: "/login")}
    end
  end

  def on_mount(:guest_only, _params, session, socket) do
    case session["token"] && Bdl.Accounts.Tokens.verify(session["token"]) do
      {:ok, _} -> {:halt, redirect(socket, to: "/")}
      _ -> {:cont, assign(socket, :current_user, nil)}
    end
  end
end
```

### Step 7 — Router Updates
```elixir
# Add live_session groups FIRST
live_session :guest, on_mount: [{BdlWeb.LiveAuth, :guest_only}] do
  live "/login", Auth.AuthLive, :login
  live "/register", Auth.AuthLive, :register
end

live_session :authenticated, on_mount: [{BdlWeb.LiveAuth, :require_auth}] do
  live "/dashboard", DashboardLive
end

# Public (no auth check)
live_session :public do
  live "/", HomeLive
end
```

### Step 8 — `BdlWeb.Auth.AuthLive` (single LiveView, tab switching)
- One LiveView handles both login and register
- `live_action` (`:login` / `:register`) drives which tab is active
- Events: `switch_tab`, `submit_login`, `submit_register`
- On success: put JWT in session, redirect

---

## Files to Create/Edit

| File | Action |
|---|---|
| `priv/repo/migrations/XXXX_add_auth_fields_to_users.exs` | Create |
| `lib/bdl/accounts/user.ex` | Edit — add attributes + actions |
| `lib/bdl/accounts/tokens.ex` | Edit — implement JWT |
| `lib/bdl/accounts/accounts.ex` | Edit — add authenticate/2 |
| `lib/bdl_web/plugs/auth.ex` | Edit — implement plug |
| `lib/bdl_web/live_auth.ex` | Create — on_mount hook |
| `lib/bdl_web/router.ex` | Edit — live_session groups |
| `lib/bdl_web/live/auth/auth_live.ex` | Create |
| `lib/bdl_web/live/auth/auth_live.html.heex` | Create |

---

## Checklist

### Backend
- [x] Migration created and run (`add_auth_fields_to_users`)
- [x] `User` resource has register + get_by_email actions
- [x] `Tokens` module generates and verifies JWT (Joken HS256, 7-day exp)
- [x] `Accounts.authenticate/2` works (Pbkdf2 verify)
- [x] `Plugs.Auth` assigns current_user to conn
- [x] `LiveAuth` on_mount hooks: `:mount_current_user`, `:require_auth`, `:guest_only`

### Frontend
- [x] Dark gradient background matches legacy (`from-[#181F27] via-[#303E4E] to-[#181F27]`)
- [x] Two-column desktop layout (branding left, card right)
- [x] Tab switcher (Login / Sign Up) with yellow active state
- [x] Login form fields (email, password, remember me, forgot password)
- [x] Register form fields + real-time password requirements checklist
- [x] Yellow primary buttons (`bg-[#FFD20A]`)
- [x] Error/success message styling (red banner)
- [x] Back to home button (top-left)
- [x] Mobile responsive (single column)

### Auth Flow
- [x] Register → creates user in DB → JWT → redirect to `/` via SessionController
- [x] Login → verifies credentials → JWT → redirect to `/` via SessionController
- [x] `/dashboard` without login → redirect to `/login`
- [x] Already logged in visiting `/login` → redirect to `/`

---

## Known Skips for Day 2
- Email verification (6-digit code) — skip for now, add on Day 6
- Google OAuth — skip, add on Day 8
- Forgot password flow — skip, add on Day 6
- Phone input country selector — use plain tel input for now
