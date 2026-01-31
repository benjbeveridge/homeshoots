defmodule HomeShoots.Accounts.Company do
  @moduledoc """
  Schema for companies (tenants) in the multi-tenant SaaS architecture.

  Each company represents a separate business using HomeShoots.
  Companies have their own subdomain (e.g., acme.homeshoots.com) and all
  data is isolated per company.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.{User, Photographer, Client}
  alias HomeShoots.Scheduling.Territory
  alias HomeShoots.Catalog.Product
  alias HomeShoots.Commerce.Order

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "companies" do
    field :name, :string
    field :slug, :string
    field :subdomain, :string
    field :logo_url, :string
    field :primary_color, :string, default: "#3B82F6"
    field :timezone, :string, default: "America/Denver"
    field :settings, :map, default: %{}
    field :active, :boolean, default: true
    field :subscription_status, :string, default: "trial"

    has_many :users, User
    has_many :photographers, Photographer
    has_many :clients, Client
    has_many :territories, Territory
    has_many :products, Product
    has_many :orders, Order

    timestamps(type: :utc_datetime)
  end

  @subscription_statuses ~w(trial active past_due cancelled)

  def subscription_statuses, do: @subscription_statuses

  @required_fields ~w(name slug)a
  @optional_fields ~w(subdomain logo_url primary_color timezone settings active subscription_status)a

  @doc """
  Changeset for creating a new company.
  """
  def changeset(company, attrs) do
    company
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 2, max: 100)
    |> validate_slug()
    |> validate_subdomain()
    |> validate_color()
    |> validate_inclusion(:subscription_status, @subscription_statuses)
    |> unique_constraint(:slug)
    |> unique_constraint(:subdomain)
  end

  @doc """
  Admin changeset for updating company settings.
  """
  def admin_changeset(company, attrs) do
    company
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 2, max: 100)
    |> validate_slug()
    |> validate_subdomain()
    |> validate_color()
    |> validate_inclusion(:subscription_status, @subscription_statuses)
    |> unique_constraint(:slug)
    |> unique_constraint(:subdomain)
  end

  defp validate_slug(changeset) do
    changeset
    |> validate_length(:slug, min: 2, max: 50)
    |> validate_format(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$|^[a-z0-9]$/,
      message: "must be lowercase alphanumeric with hyphens, cannot start or end with hyphen"
    )
  end

  defp validate_subdomain(changeset) do
    changeset
    |> validate_length(:subdomain, max: 50)
    |> validate_format(:subdomain, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$|^[a-z0-9]$/,
      message: "must be lowercase alphanumeric with hyphens, cannot start or end with hyphen"
    )
    |> validate_subdomain_reserved()
  end

  @reserved_subdomains ~w(www app api admin dashboard staging dev test localhost mail ftp)

  defp validate_subdomain_reserved(changeset) do
    subdomain = get_change(changeset, :subdomain)

    if subdomain && subdomain in @reserved_subdomains do
      add_error(changeset, :subdomain, "is reserved and cannot be used")
    else
      changeset
    end
  end

  defp validate_color(changeset) do
    changeset
    |> validate_format(:primary_color, ~r/^#[0-9A-Fa-f]{6}$/,
      message: "must be a valid hex color code (e.g., #3B82F6)"
    )
  end

  @doc """
  Generates a slug from the company name.
  """
  def generate_slug(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  def generate_slug(_), do: ""
end
