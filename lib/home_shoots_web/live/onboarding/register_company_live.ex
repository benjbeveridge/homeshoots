defmodule HomeShootsWeb.Onboarding.RegisterCompanyLive do
  @moduledoc """
  LiveView for company registration in the SaaS onboarding flow.

  Creates both a company and its owner user in a single transaction,
  then sends a magic link for the owner to confirm their account.
  """
  use HomeShootsWeb, :live_view

  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.{Company, User}

  @impl true
  def mount(_params, _session, socket) do
    company_changeset = Accounts.change_company(%Company{})
    user_changeset = User.registration_changeset(%User{}, %{})

    {:ok,
     socket
     |> assign(:page_title, "Start Your Free Trial")
     |> assign(:step, :company)
     |> assign(:company_form, to_form(company_changeset, as: "company"))
     |> assign(:user_form, to_form(user_changeset, as: "user"))
     |> assign(:company_data, %{})
     |> assign(:submitting, false)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-900 via-indigo-950 to-slate-900 flex items-center justify-center p-4">
      <!-- Background decoration -->
      <div class="absolute inset-0 overflow-hidden pointer-events-none">
        <div class="absolute top-1/4 -left-20 w-96 h-96 bg-blue-500/10 rounded-full blur-3xl"></div>
        <div class="absolute bottom-1/4 -right-20 w-96 h-96 bg-indigo-500/10 rounded-full blur-3xl"></div>
        <div class="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[800px] h-[800px] bg-gradient-to-r from-blue-500/5 to-indigo-500/5 rounded-full blur-3xl"></div>
      </div>

      <div class="relative w-full max-w-xl">
        <!-- Logo and Header -->
        <div class="text-center mb-8">
          <a href="/" class="inline-flex items-center gap-3 group mb-6">
            <div class="relative">
              <div class="absolute inset-0 bg-gradient-to-br from-blue-400 to-indigo-600 rounded-2xl blur-xl opacity-50 group-hover:opacity-75 transition-opacity"></div>
              <div class="relative bg-gradient-to-br from-blue-400 to-indigo-600 p-3 rounded-2xl">
                <.icon name="hero-camera" class="size-8 text-white" />
              </div>
            </div>
            <span class="text-3xl font-bold text-white">HomeShoots</span>
          </a>
          <h1 class="text-2xl font-bold text-white mb-2">
            <%= if @step == :company, do: "Create Your Company", else: "Set Up Your Account" %>
          </h1>
          <p class="text-slate-400">
            <%= if @step == :company do %>
              Start your 14-day free trial. No credit card required.
            <% else %>
              Almost there! Create your owner account to get started.
            <% end %>
          </p>
        </div>

        <!-- Progress Steps -->
        <div class="flex items-center justify-center mb-8">
          <div class="flex items-center gap-3">
            <div class={[
              "flex items-center justify-center w-10 h-10 rounded-full text-sm font-semibold transition-all",
              @step == :company && "bg-gradient-to-r from-blue-500 to-indigo-600 text-white shadow-lg shadow-blue-500/30",
              @step == :user && "bg-emerald-500 text-white"
            ]}>
              <%= if @step == :user do %>
                <.icon name="hero-check" class="size-5" />
              <% else %>
                1
              <% end %>
            </div>
            <div class={[
              "w-16 h-1 rounded-full transition-all",
              @step == :user && "bg-gradient-to-r from-emerald-500 to-blue-500",
              @step == :company && "bg-slate-700"
            ]}></div>
            <div class={[
              "flex items-center justify-center w-10 h-10 rounded-full text-sm font-semibold transition-all",
              @step == :user && "bg-gradient-to-r from-blue-500 to-indigo-600 text-white shadow-lg shadow-blue-500/30",
              @step == :company && "bg-slate-700 text-slate-400"
            ]}>
              2
            </div>
          </div>
        </div>

        <!-- Form Card -->
        <div class="bg-white/5 backdrop-blur-xl border border-white/10 rounded-3xl p-8 shadow-2xl">
          <%= if @step == :company do %>
            <.form
              for={@company_form}
              phx-change="validate_company"
              phx-submit="next_step"
              class="space-y-6"
            >
              <div>
                <label class="block text-sm font-medium text-slate-300 mb-2">Company Name</label>
                <.input
                  field={@company_form[:name]}
                  type="text"
                  placeholder="Acme Real Estate Photography"
                  class="w-full bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20"
                  phx-debounce="300"
                  autocomplete="organization"
                />
              </div>

              <div>
                <label class="block text-sm font-medium text-slate-300 mb-2">
                  Company URL
                  <span class="text-slate-500 font-normal ml-1">(your subdomain)</span>
                </label>
                <div class="flex items-center">
                  <.input
                    field={@company_form[:slug]}
                    type="text"
                    placeholder="acme"
                    class="flex-1 bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20 rounded-r-none"
                    phx-debounce="300"
                    autocomplete="off"
                  />
                  <span class="px-4 py-2 bg-slate-800 border border-l-0 border-white/10 text-slate-400 text-sm rounded-r-lg">
                    .homeshoots.com
                  </span>
                </div>
                <p class="mt-2 text-xs text-slate-500">
                  This will be your booking URL. Lowercase letters, numbers, and hyphens only.
                </p>
              </div>

              <div>
                <label class="block text-sm font-medium text-slate-300 mb-2">
                  Timezone
                </label>
                <.input
                  field={@company_form[:timezone]}
                  type="select"
                  options={timezone_options()}
                  class="w-full bg-white/5 border-white/10 text-white focus:border-blue-500 focus:ring-blue-500/20"
                />
              </div>

              <button
                type="submit"
                class="w-full py-3 px-4 bg-gradient-to-r from-blue-500 to-indigo-600 hover:from-blue-600 hover:to-indigo-700 text-white font-semibold rounded-xl shadow-lg shadow-blue-500/25 transition-all hover:shadow-blue-500/40 hover:scale-[1.02] active:scale-[0.98]"
              >
                Continue
                <.icon name="hero-arrow-right" class="size-5 ml-2 inline" />
              </button>
            </.form>
          <% else %>
            <.form
              for={@user_form}
              phx-change="validate_user"
              phx-submit="create_company"
              class="space-y-6"
            >
              <div class="grid grid-cols-2 gap-4">
                <div>
                  <label class="block text-sm font-medium text-slate-300 mb-2">First Name</label>
                  <.input
                    field={@user_form[:first_name]}
                    type="text"
                    placeholder="John"
                    class="w-full bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20"
                    phx-debounce="300"
                    autocomplete="given-name"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-slate-300 mb-2">Last Name</label>
                  <.input
                    field={@user_form[:last_name]}
                    type="text"
                    placeholder="Doe"
                    class="w-full bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20"
                    phx-debounce="300"
                    autocomplete="family-name"
                  />
                </div>
              </div>

              <div>
                <label class="block text-sm font-medium text-slate-300 mb-2">Email Address</label>
                <.input
                  field={@user_form[:email]}
                  type="email"
                  placeholder="john@example.com"
                  class="w-full bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20"
                  phx-debounce="300"
                  autocomplete="email"
                />
                <p class="mt-2 text-xs text-slate-500">
                  We'll send you a magic link to sign in - no password needed.
                </p>
              </div>

              <div>
                <label class="block text-sm font-medium text-slate-300 mb-2">
                  Phone Number
                  <span class="text-slate-500 font-normal ml-1">(optional)</span>
                </label>
                <.input
                  field={@user_form[:phone]}
                  type="tel"
                  placeholder="+1 (555) 123-4567"
                  class="w-full bg-white/5 border-white/10 text-white placeholder:text-slate-500 focus:border-blue-500 focus:ring-blue-500/20"
                  phx-debounce="300"
                  autocomplete="tel"
                />
              </div>

              <!-- Company Summary -->
              <div class="bg-slate-800/50 rounded-xl p-4 border border-slate-700">
                <h3 class="text-sm font-medium text-slate-300 mb-2">Creating company:</h3>
                <div class="flex items-center gap-3">
                  <div class="w-10 h-10 rounded-lg bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center">
                    <.icon name="hero-building-office" class="size-5 text-white" />
                  </div>
                  <div>
                    <div class="font-medium text-white"><%= @company_data[:name] || "Your Company" %></div>
                    <div class="text-sm text-slate-400"><%= @company_data[:slug] || "company" %>.homeshoots.com</div>
                  </div>
                </div>
              </div>

              <div class="flex gap-4">
                <button
                  type="button"
                  phx-click="back_to_company"
                  class="flex-1 py-3 px-4 bg-slate-700 hover:bg-slate-600 text-white font-semibold rounded-xl transition-all"
                >
                  <.icon name="hero-arrow-left" class="size-5 mr-2 inline" />
                  Back
                </button>
                <button
                  type="submit"
                  disabled={@submitting}
                  class={[
                    "flex-1 py-3 px-4 bg-gradient-to-r from-blue-500 to-indigo-600 text-white font-semibold rounded-xl shadow-lg shadow-blue-500/25 transition-all",
                    !@submitting && "hover:from-blue-600 hover:to-indigo-700 hover:shadow-blue-500/40 hover:scale-[1.02] active:scale-[0.98]",
                    @submitting && "opacity-75 cursor-not-allowed"
                  ]}
                >
                  <%= if @submitting do %>
                    <span class="loading loading-spinner loading-sm mr-2"></span>
                    Creating...
                  <% else %>
                    Create Company
                  <% end %>
                </button>
              </div>
            </.form>
          <% end %>

          <!-- Terms -->
          <p class="mt-6 text-center text-xs text-slate-500">
            By creating an account, you agree to our
            <a href="#" class="text-blue-400 hover:text-blue-300">Terms of Service</a>
            and
            <a href="#" class="text-blue-400 hover:text-blue-300">Privacy Policy</a>.
          </p>
        </div>

        <!-- Sign in link -->
        <p class="mt-6 text-center text-slate-400">
          Already have an account?
          <.link href={~p"/users/log-in"} class="text-blue-400 hover:text-blue-300 font-medium">
            Sign in
          </.link>
        </p>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("validate_company", %{"company" => company_params}, socket) do
    # Auto-generate slug from name if slug is empty
    company_params = maybe_generate_slug(company_params)

    changeset =
      %Company{}
      |> Company.changeset(company_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :company_form, to_form(changeset, as: "company"))}
  end

  @impl true
  def handle_event("next_step", %{"company" => company_params}, socket) do
    company_params = maybe_generate_slug(company_params)

    # Set subdomain to slug if not provided
    company_params =
      if company_params["subdomain"] in [nil, ""] do
        Map.put(company_params, "subdomain", company_params["slug"])
      else
        company_params
      end

    changeset =
      %Company{}
      |> Company.changeset(company_params)
      |> Map.put(:action, :validate)

    if changeset.valid? do
      # Create a temporary changeset with a placeholder company_id for validation
      user_changeset =
        %User{}
        |> User.registration_changeset(%{company_id: Ecto.UUID.generate()})

      {:noreply,
       socket
       |> assign(:step, :user)
       |> assign(:company_data, company_params)
       |> assign(:user_form, to_form(user_changeset, as: "user"))}
    else
      {:noreply, assign(socket, :company_form, to_form(changeset, as: "company"))}
    end
  end

  @impl true
  def handle_event("back_to_company", _params, socket) do
    company_changeset =
      %Company{}
      |> Company.changeset(socket.assigns.company_data)

    {:noreply,
     socket
     |> assign(:step, :company)
     |> assign(:company_form, to_form(company_changeset, as: "company"))}
  end

  @impl true
  def handle_event("validate_user", %{"user" => user_params}, socket) do
    # Add a temporary company_id for validation purposes
    user_params = Map.put(user_params, "company_id", Ecto.UUID.generate())

    changeset =
      %User{}
      |> User.registration_changeset(user_params, validate_unique: false)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :user_form, to_form(changeset, as: "user"))}
  end

  @impl true
  def handle_event("create_company", %{"user" => user_params}, socket) do
    socket = assign(socket, :submitting, true)

    company_params = socket.assigns.company_data
    # Remove temporary company_id - the real one will be set by create_company_with_owner
    user_params = Map.delete(user_params, "company_id")

    case Accounts.create_company_with_owner(company_params, user_params) do
      {:ok, %{company: _company, user: user}} ->
        # Send magic link email for the owner to confirm
        {:ok, _} =
          Accounts.deliver_login_instructions(
            user,
            &url(~p"/users/log-in/#{&1}")
          )

        {:noreply,
         socket
         |> assign(:submitting, false)
         |> put_flash(:info, "Company created! Check your email for a sign-in link.")
         |> redirect(to: ~p"/users/log-in")}

      {:error, changeset} ->
        # Determine which step has the error
        error_field =
          changeset.errors
          |> Keyword.keys()
          |> List.first()

        company_fields = [:name, :slug, :subdomain, :timezone]

        if error_field in company_fields do
          # Company error - go back to company step
          company_changeset =
            %Company{}
            |> Company.changeset(company_params)
            |> Map.put(:action, :validate)
            |> merge_error(changeset, error_field)

          {:noreply,
           socket
           |> assign(:submitting, false)
           |> assign(:step, :company)
           |> assign(:company_form, to_form(company_changeset, as: "company"))}
        else
          # User error - stay on user step
          # Re-add temporary company_id for form display
          user_params = Map.put(user_params, "company_id", Ecto.UUID.generate())

          user_changeset =
            %User{}
            |> User.registration_changeset(user_params, validate_unique: false)
            |> Map.put(:action, :validate)
            |> merge_errors(changeset)

          {:noreply,
           socket
           |> assign(:submitting, false)
           |> assign(:user_form, to_form(user_changeset, as: "user"))}
        end
    end
  end

  defp maybe_generate_slug(%{"name" => name, "slug" => slug} = params)
       when slug in [nil, ""] and name not in [nil, ""] do
    Map.put(params, "slug", Company.generate_slug(name))
  end

  defp maybe_generate_slug(params), do: params

  defp merge_error(changeset, source_changeset, field) do
    case Keyword.get(source_changeset.errors, field) do
      nil -> changeset
      error -> Ecto.Changeset.add_error(changeset, field, elem(error, 0), elem(error, 1))
    end
  end

  defp merge_errors(changeset, source_changeset) do
    Enum.reduce(source_changeset.errors, changeset, fn {field, {msg, opts}}, acc ->
      Ecto.Changeset.add_error(acc, field, msg, opts)
    end)
  end

  defp timezone_options do
    [
      {"Pacific Time (US & Canada)", "America/Los_Angeles"},
      {"Mountain Time (US & Canada)", "America/Denver"},
      {"Central Time (US & Canada)", "America/Chicago"},
      {"Eastern Time (US & Canada)", "America/New_York"},
      {"Alaska", "America/Anchorage"},
      {"Hawaii", "Pacific/Honolulu"},
      {"Arizona", "America/Phoenix"},
      {"UTC", "Etc/UTC"}
    ]
  end
end
