defmodule PropertyLiveWeb.Router do
  use PropertyLiveWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PropertyLiveWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # ---------------------------------------------------------------------------
  # live_session — groups LiveViews that share a WebSocket connection.
  #
  # When a user navigates between routes in the SAME live_session using
  # live navigation (navigate={~p"/..."}), the WebSocket stays alive and
  # Phoenix just swaps the LiveView. No new HTTP request, no page reload.
  #
  # If you navigate OUTSIDE the live_session (or use a regular <a href>),
  # you get a full HTTP request and a fresh WebSocket on the next page.
  #
  # In a real app you'd have separate sessions for public vs authenticated:
  #   live_session :public do ... end
  #   live_session :authenticated, on_mount: [PropertyLiveWeb.UserAuth] do ... end
  # ---------------------------------------------------------------------------
  scope "/", PropertyLiveWeb do
    pipe_through :browser

    live_session :property_manager do
      # :index, :show, :new, :edit are action atoms — available as @live_action
      # in the LiveView. One module can handle multiple actions (e.g. new/edit form).
      live "/", DashboardLive, :index
      live "/properties", PropertiesLive, :index
      live "/properties/:id", PropertyDetailLive, :show
    end
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:property_live, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: PropertyLiveWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
