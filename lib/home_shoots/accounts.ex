defmodule HomeShoots.Accounts do
  @moduledoc """
  The Accounts context.

  Handles user authentication, company management, photographer profiles,
  and client profiles in a multi-tenant environment.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.{User, UserToken, UserNotifier, Photographer, Client, Company, Scope}

  ## Companies

  @doc """
  Gets a company by its subdomain.

  Returns nil if no company is found or if the company is inactive.
  """
  def get_company_by_subdomain(subdomain) when is_binary(subdomain) do
    Repo.get_by(Company, subdomain: subdomain, active: true)
  end

  @doc """
  Gets a company by its slug.
  """
  def get_company_by_slug(slug) when is_binary(slug) do
    Repo.get_by(Company, slug: slug)
  end

  @doc """
  Gets a single company.
  """
  def get_company!(id), do: Repo.get!(Company, id)

  @doc """
  Creates a company.
  """
  def create_company(attrs \\ %{}) do
    %Company{}
    |> Company.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a company.
  """
  def update_company(%Company{} = company, attrs) do
    company
    |> Company.admin_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Creates a company with an owner user in a single transaction.

  This is the main entry point for company registration in the SaaS onboarding flow.

  ## Params
    - company_attrs: Map with :name, :slug, :subdomain (optional)
    - user_attrs: Map with :email, :first_name, :last_name, :password (optional)

  Returns `{:ok, %{company: company, user: user}}` or `{:error, changeset}`
  """
  def create_company_with_owner(company_attrs, user_attrs) do
    Repo.transact(fn ->
      with {:ok, company} <- create_company(company_attrs) do
        user_attrs =
          user_attrs
          |> Map.put(:company_id, company.id)
          |> Map.put(:role, "owner")

        case register_user(user_attrs) do
          {:ok, user} ->
            {:ok, %{company: company, user: user}}

          {:error, changeset} ->
            {:error, changeset}
        end
      end
    end)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking company changes.
  """
  def change_company(%Company{} = company, attrs \\ %{}) do
    Company.changeset(company, attrs)
  end

  ## Photographers

  @doc """
  Lists all photographers for a company with their associated users and territories.
  """
  def list_photographers(%Scope{} = scope) do
    Photographer
    |> where([p], p.company_id == ^Scope.company_id!(scope))
    |> preload([:user, :territories])
    |> order_by([p], asc: p.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets a single photographer with user preloaded, scoped to company.

  Returns nil if photographer doesn't belong to the company.
  """
  def get_photographer(%Scope{} = scope, id) do
    Photographer
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.id == ^id)
    |> preload([:user, :territories])
    |> Repo.one()
  end

  @doc """
  Gets a single photographer with user preloaded, scoped to company.

  Raises if not found.
  """
  def get_photographer!(%Scope{} = scope, id) do
    case get_photographer(scope, id) do
      nil -> raise Ecto.NoResultsError, queryable: Photographer
      photographer -> photographer
    end
  end

  @doc """
  Gets a photographer by their user ID, scoped to company.
  """
  def get_photographer_by_user(%Scope{} = scope, user_id) do
    Photographer
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.user_id == ^user_id)
    |> preload([:user, :territories])
    |> Repo.one()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking photographer changes.
  """
  def change_photographer(%Photographer{} = photographer, attrs \\ %{}) do
    Photographer.changeset(photographer, attrs)
  end

  @doc """
  Updates a photographer.
  """
  def update_photographer(%Photographer{} = photographer, attrs) do
    photographer
    |> Photographer.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a photographer.
  """
  def delete_photographer(%Photographer{} = photographer) do
    Repo.delete(photographer)
  end

  @doc """
  Creates a photographer profile for a user within a company.
  Updates the user role to "photographer".
  """
  def create_photographer(%Scope{} = scope, %User{} = user, attrs) do
    company_id = Scope.company_id!(scope)

    Repo.transact(fn ->
      # Update user role to photographer
      {:ok, user} =
        user
        |> User.admin_changeset(%{role: "photographer"})
        |> Repo.update()

      # Create photographer profile
      %Photographer{}
      |> Photographer.changeset(
        attrs
        |> Map.put(:user_id, user.id)
        |> Map.put(:company_id, company_id)
      )
      |> Repo.insert()
    end)
  end

  @doc """
  Creates a new photographer with user account and sends an invitation email.
  This creates both the User (with role="photographer", no password) and the Photographer profile.

  ## Params
    - scope: The company scope
    - user_attrs: Map with :email, :first_name, :last_name
    - photographer_attrs: Map with :hourly_rate, :per_mile_rate, :vehicle_type, :max_daily_shoots, etc.

  Returns `{:ok, %{user: user, photographer: photographer}}` or `{:error, changeset}`
  """
  def create_photographer_with_invitation(%Scope{} = scope, user_attrs, photographer_attrs) do
    company_id = Scope.company_id!(scope)

    Repo.transact(fn ->
      # Create user with photographer role (no password - will use magic link)
      user_attrs =
        user_attrs
        |> Map.put(:role, "photographer")
        |> Map.put(:company_id, company_id)

      user_changeset =
        %User{}
        |> User.admin_changeset(user_attrs)

      with {:ok, user} <- Repo.insert(user_changeset) do
        # Create photographer profile linked to user
        photographer_attrs =
          photographer_attrs
          |> Map.put(:user_id, user.id)
          |> Map.put(:company_id, company_id)

        photographer_changeset =
          %Photographer{}
          |> Photographer.changeset(photographer_attrs)

        case Repo.insert(photographer_changeset) do
          {:ok, photographer} ->
            {:ok, %{user: user, photographer: photographer}}

          {:error, changeset} ->
            {:error, changeset}
        end
      end
    end)
  end

  ## Clients

  @doc """
  Gets a client by their user ID, scoped to company.
  """
  def get_client_by_user(%Scope{} = scope, user_id) do
    Client
    |> where([c], c.company_id == ^Scope.company_id!(scope) and c.user_id == ^user_id)
    |> preload(:user)
    |> Repo.one()
  end

  @doc """
  Gets or creates a client for a user within a company.
  """
  def get_or_create_client(%Scope{} = scope, %User{} = user) do
    company_id = Scope.company_id!(scope)

    case get_client_by_user(scope, user.id) do
      nil ->
        %Client{}
        |> Client.changeset(%{user_id: user.id, company_id: company_id})
        |> Repo.insert()

      client ->
        {:ok, client}
    end
  end

  ## Database getters

  @doc """
  Gets a user by email.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil

  """
  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      %User{}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      nil

  """
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email)
    if User.valid_password?(user, password), do: user
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)

  """
  def get_user!(id), do: Repo.get!(User, id)

  ## User registration

  @doc """
  Registers a user.

  ## Examples

      iex> register_user(%{field: value})
      {:ok, %User{}}

      iex> register_user(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  ## Settings

  @doc """
  Checks whether the user is in sudo mode.

  The user is in sudo mode when the last authentication was done no further
  than 20 minutes ago. The limit can be given as second argument in minutes.
  """
  def sudo_mode?(user, minutes \\ -20)

  def sudo_mode?(%User{authenticated_at: ts}, minutes) when is_struct(ts, DateTime) do
    DateTime.after?(ts, DateTime.utc_now() |> DateTime.add(minutes, :minute))
  end

  def sudo_mode?(_user, _minutes), do: false

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.

  See `HomeShoots.Accounts.User.email_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_email(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_user_email(user, attrs \\ %{}, opts \\ []) do
    User.email_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user email using the given token.

  If the token matches, the user email is updated and the token is deleted.
  """
  def update_user_email(user, token) do
    context = "change:#{user.email}"

    Repo.transact(fn ->
      with {:ok, query} <- UserToken.verify_change_email_token_query(token, context),
           %UserToken{sent_to: email} <- Repo.one(query),
           {:ok, user} <- Repo.update(User.email_changeset(user, %{email: email})),
           {_count, _result} <-
             Repo.delete_all(from(UserToken, where: [user_id: ^user.id, context: ^context])) do
        {:ok, user}
      else
        _ -> {:error, :transaction_aborted}
      end
    end)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user password.

  See `HomeShoots.Accounts.User.password_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_password(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_user_password(user, attrs \\ %{}, opts \\ []) do
    User.password_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user password.

  Returns a tuple with the updated user, as well as a list of expired tokens.

  ## Examples

      iex> update_user_password(user, %{password: ...})
      {:ok, {%User{}, [...]}}

      iex> update_user_password(user, %{password: "too short"})
      {:error, %Ecto.Changeset{}}

  """
  def update_user_password(user, attrs) do
    user
    |> User.password_changeset(attrs)
    |> update_user_and_delete_all_tokens()
  end

  ## Session

  @doc """
  Generates a session token.
  """
  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Gets the user with the given signed token.

  If the token is valid `{user, token_inserted_at}` is returned, otherwise `nil` is returned.

  ## Options
    - `:preload` - List of associations to preload (e.g., `[:company]`)
  """
  def get_user_by_session_token(token, opts \\ []) do
    {:ok, query} = UserToken.verify_session_token_query(token)

    case Repo.one(query) do
      {user, inserted_at} ->
        preloads = Keyword.get(opts, :preload, [])
        user = if preloads != [], do: Repo.preload(user, preloads), else: user
        {user, inserted_at}

      nil ->
        nil
    end
  end

  @doc """
  Gets the user with the given magic link token.
  """
  def get_user_by_magic_link_token(token) do
    with {:ok, query} <- UserToken.verify_magic_link_token_query(token),
         {user, _token} <- Repo.one(query) do
      user
    else
      _ -> nil
    end
  end

  @doc """
  Logs the user in by magic link.

  There are three cases to consider:

  1. The user has already confirmed their email. They are logged in
     and the magic link is expired.

  2. The user has not confirmed their email and no password is set.
     In this case, the user gets confirmed, logged in, and all tokens -
     including session ones - are expired. In theory, no other tokens
     exist but we delete all of them for best security practices.

  3. The user has not confirmed their email but a password is set.
     This cannot happen in the default implementation but may be the
     source of security pitfalls. See the "Mixing magic link and password registration" section of
     `mix help phx.gen.auth`.
  """
  def login_user_by_magic_link(token) do
    {:ok, query} = UserToken.verify_magic_link_token_query(token)

    case Repo.one(query) do
      # Prevent session fixation attacks by disallowing magic links for unconfirmed users with password
      {%User{confirmed_at: nil, hashed_password: hash}, _token} when not is_nil(hash) ->
        raise """
        magic link log in is not allowed for unconfirmed users with a password set!

        This cannot happen with the default implementation, which indicates that you
        might have adapted the code to a different use case. Please make sure to read the
        "Mixing magic link and password registration" section of `mix help phx.gen.auth`.
        """

      {%User{confirmed_at: nil} = user, _token} ->
        user
        |> User.confirm_changeset()
        |> update_user_and_delete_all_tokens()

      {user, token} ->
        Repo.delete!(token)
        {:ok, {user, []}}

      nil ->
        {:error, :not_found}
    end
  end

  @doc ~S"""
  Delivers the update email instructions to the given user.

  ## Examples

      iex> deliver_user_update_email_instructions(user, current_email, &url(~p"/users/settings/confirm-email/#{&1}"))
      {:ok, %{to: ..., body: ...}}

  """
  def deliver_user_update_email_instructions(%User{} = user, current_email, update_email_url_fun)
      when is_function(update_email_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "change:#{current_email}")

    Repo.insert!(user_token)
    UserNotifier.deliver_update_email_instructions(user, update_email_url_fun.(encoded_token))
  end

  @doc """
  Delivers the magic link login instructions to the given user.
  """
  def deliver_login_instructions(%User{} = user, magic_link_url_fun)
      when is_function(magic_link_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "login")
    Repo.insert!(user_token)
    UserNotifier.deliver_login_instructions(user, magic_link_url_fun.(encoded_token))
  end

  @doc """
  Deletes the signed token with the given context.
  """
  def delete_user_session_token(token) do
    Repo.delete_all(from(UserToken, where: [token: ^token, context: "session"]))
    :ok
  end

  ## Token helper

  defp update_user_and_delete_all_tokens(changeset) do
    Repo.transact(fn ->
      with {:ok, user} <- Repo.update(changeset) do
        tokens_to_expire = Repo.all_by(UserToken, user_id: user.id)

        Repo.delete_all(from(t in UserToken, where: t.id in ^Enum.map(tokens_to_expire, & &1.id)))

        {:ok, {user, tokens_to_expire}}
      end
    end)
  end
end
