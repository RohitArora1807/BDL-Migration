defmodule BdlWeb.Router do
  use BdlWeb, :router
  use AshAuthentication.Phoenix.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {BdlWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers, %{
      "cross-origin-opener-policy" => "same-origin-allow-popups",
      "cross-origin-embedder-policy" => "unsafe-none",
      "referrer-policy" => "strict-origin-when-cross-origin"
    }
    plug BdlWeb.Plugs.RememberMe
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", BdlWeb do
    pipe_through :browser

    # Public routes — loads current_user if session exists, doesn't block
    live_session :public, on_mount: [{BdlWeb.LiveAuth, :mount_current_user}] do
      live "/", HomeLive
      live "/properties", Properties.IndexLive
      live "/properties/:id", Properties.ShowLive
    end

    # Guest-only routes — redirects to / if already logged in
    live_session :guest, on_mount: [{BdlWeb.LiveAuth, :guest_only}] do
      live "/login", Auth.AuthLive, :login
      live "/register", Auth.AuthLive, :register
      live "/forgot-password", Auth.ForgotPasswordLive
    end

    # Authenticated routes — buyers and sellers
    live_session :authenticated, on_mount: [{BdlWeb.LiveAuth, :require_auth}] do
      live "/dashboard", DashboardLive
      live "/profile", Buyer.ProfileLive
      live "/become-a-buyer", Buyer.OnboardingLive
      live "/become-a-buyer/:step", Buyer.OnboardingLive
      live "/become-a-seller", Seller.OnboardingLive
      live "/list-property", Properties.SubmitLive
    end

    # Admin-only routes
    live_session :admin, on_mount: [{BdlWeb.LiveAuth, :require_admin}] do
      live "/admin", Admin.DashboardLive
      live "/admin/buyers", Admin.BuyersLive
      live "/admin/sellers", Admin.SellersLive
      live "/admin/properties", Admin.PropertiesLive
      live "/admin/properties/:id", Admin.ReviewLive
    end

    # Super-admin-only routes
    live_session :super_admin, on_mount: [{BdlWeb.LiveAuth, :require_super_admin}] do
      live "/admin/users", Admin.UsersLive
    end

    # Inspector portal — accessible by inspectors and admins
    live_session :inspector, on_mount: [{BdlWeb.LiveAuth, :require_inspector}] do
      live "/inspector", Inspector.PortalLive
      live "/inspector/:id", Inspector.ReportLive
    end

    # Session management
    post "/auth/session", SessionController, :create
    delete "/auth/session", SessionController, :delete
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:bdl, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: BdlWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
