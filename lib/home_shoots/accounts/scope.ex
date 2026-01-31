defmodule HomeShoots.Accounts.Scope do
  @moduledoc """
  Defines the scope of the caller to be used throughout the app.

  The `HomeShoots.Accounts.Scope` allows public interfaces to receive
  information about the caller, such as if the call is initiated from an
  end-user, and if so, which user and company. Additionally, such a scope
  can carry fields such as "super user" or other privileges for use as
  authorization, or to ensure specific code paths can only be accessed
  for a given scope.

  It is useful for logging as well as for scoping pubsub subscriptions and
  broadcasts when a caller subscribes to an interface or performs a particular
  action.

  ## Multi-Tenancy

  The scope includes a `company` field that represents the current tenant
  context. All data operations should be scoped to the company to ensure
  proper data isolation between tenants.
  """

  alias HomeShoots.Accounts.{User, Company}

  defstruct user: nil, company: nil

  @type t :: %__MODULE__{
          user: User.t() | nil,
          company: Company.t() | nil
        }

  @doc """
  Creates a scope for the given user.

  If the user has a preloaded company, it will be included in the scope.
  Returns a scope with nil user and company if no user is given.
  """
  def for_user(nil), do: %__MODULE__{user: nil, company: nil}

  def for_user(%User{company: %Company{} = company} = user) do
    %__MODULE__{user: user, company: company}
  end

  def for_user(%User{} = user) do
    # User without preloaded company - company will be nil
    %__MODULE__{user: user, company: nil}
  end

  @doc """
  Creates a scope with just a company (for public/unauthenticated requests).

  Useful for public booking pages where there's no logged-in user but we
  still need company context from the subdomain.
  """
  def for_company(%Company{} = company) do
    %__MODULE__{user: nil, company: company}
  end

  def for_company(nil), do: %__MODULE__{user: nil, company: nil}

  @doc """
  Returns the company ID from the scope.

  Raises if there is no company context.
  """
  def company_id!(%__MODULE__{company: %Company{id: id}}), do: id
  def company_id!(_), do: raise("No company context available in scope")

  @doc """
  Returns the company ID from the scope, or nil if not present.
  """
  def company_id(%__MODULE__{company: %Company{id: id}}), do: id
  def company_id(_), do: nil

  @doc """
  Returns the user ID from the scope, or nil if not present.
  """
  def user_id(%__MODULE__{user: %User{id: id}}), do: id
  def user_id(_), do: nil

  @doc """
  Checks if the scope has a company context.
  """
  def has_company?(%__MODULE__{company: %Company{}}), do: true
  def has_company?(_), do: false

  @doc """
  Checks if the scope has an authenticated user.
  """
  def authenticated?(%__MODULE__{user: %User{}}), do: true
  def authenticated?(_), do: false

  @doc """
  Checks if the user has owner or admin role within their company.
  """
  def admin?(%__MODULE__{user: %User{role: role}}) when role in ~w(owner admin), do: true
  def admin?(_), do: false

  @doc """
  Checks if the user has owner role.
  """
  def owner?(%__MODULE__{user: %User{role: "owner"}}), do: true
  def owner?(_), do: false

  @doc """
  Checks if the user has photographer role.
  """
  def photographer?(%__MODULE__{user: %User{role: "photographer"}}), do: true
  def photographer?(_), do: false

  @doc """
  Checks if the user has client role.
  """
  def client?(%__MODULE__{user: %User{role: "client"}}), do: true
  def client?(_), do: false
end
