defmodule HomeShootsWeb.Router do
  use HomeShootsWeb, :router

  import HomeShootsWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {HomeShootsWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :require_admin do
    plug HomeShootsWeb.Plugs.RequireAdmin
  end

  pipeline :require_photographer do
    plug HomeShootsWeb.Plugs.RequirePhotographer
  end

  # Require company context for multi-tenant routes
  pipeline :require_company do
    plug :require_company_context
  end

  scope "/", HomeShootsWeb do
    pipe_through :browser

    get "/", PageController, :home
    live "/book", BookingLive, :index
  end

  # Admin routes
  scope "/admin", HomeShootsWeb.Admin do
    pipe_through [:browser, :require_authenticated_user, :require_company, :require_admin]

    live "/", DashboardLive, :index
    live "/orders", OrdersLive, :index
    live "/orders/new", OrdersLive, :new
    live "/orders/:id", OrdersLive, :show
    live "/photographers", PhotographersLive, :index
    live "/photographers/new", PhotographersLive, :new
    live "/photographers/:id/edit", PhotographersLive, :edit
    live "/territories", TerritoriesLive, :index
    live "/territories/new", TerritoriesLive, :new
    live "/territories/:id/edit", TerritoriesLive, :edit
    live "/products", ProductsLive, :index
    live "/products/new", ProductsLive, :new_product
    live "/products/:id/edit", ProductsLive, :edit_product
    live "/products/add-ons/new", ProductsLive, :new_add_on
    live "/products/add-ons/:id/edit", ProductsLive, :edit_add_on
    live "/pricing", PricingLive, :index
  end

  # Photographer routes
  scope "/photographer", HomeShootsWeb.Photographer do
    pipe_through [:browser, :require_authenticated_user, :require_company, :require_photographer]

    live "/", DashboardLive, :index
    live "/schedule", ScheduleLive, :index
  end

  # Client routes
  scope "/dashboard", HomeShootsWeb.Client do
    pipe_through [:browser, :require_authenticated_user, :require_company]

    live "/", DashboardLive, :index
    live "/bookings", BookingsLive, :index
  end

  # Other scopes may use custom stacks.
  # scope "/api", HomeShootsWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:home_shoots, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: HomeShootsWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  scope "/", HomeShootsWeb do
    pipe_through [:browser, :redirect_if_user_is_authenticated]

    get "/users/register", UserRegistrationController, :new
    post "/users/register", UserRegistrationController, :create
  end

  # Company registration (SaaS onboarding)
  scope "/", HomeShootsWeb.Onboarding do
    pipe_through [:browser, :redirect_if_user_is_authenticated]

    live "/register", RegisterCompanyLive, :index
  end

  scope "/", HomeShootsWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/users/settings", UserSettingsController, :edit
    put "/users/settings", UserSettingsController, :update
    get "/users/settings/confirm-email/:token", UserSettingsController, :confirm_email
  end

  scope "/", HomeShootsWeb do
    pipe_through [:browser]

    get "/users/log-in", UserSessionController, :new
    get "/users/log-in/:token", UserSessionController, :confirm
    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
