defmodule HomeShoots.Pricing do
  @moduledoc """
  The Pricing context.
  Manages pricing policies and adjustments.
  All operations are scoped to a company for multi-tenancy.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.Scope
  alias HomeShoots.Pricing.{PricingPolicy, PricingAdjustment}

  # Policies

  def list_pricing_policies(%Scope{} = scope, opts \\ []) do
    PricingPolicy
    |> where([p], p.company_id == ^Scope.company_id!(scope))
    |> filter_policies(opts)
    |> order_by([p], [desc: p.priority, asc: p.name])
    |> Repo.all()
  end

  defp filter_policies(query, opts) do
    Enum.reduce(opts, query, fn
      {:active, true}, q -> where(q, [p], p.active == true)
      {:product_id, id}, q -> where(q, [p], p.product_id == ^id or is_nil(p.product_id))
      {:territory_id, id}, q -> where(q, [p], p.territory_id == ^id or is_nil(p.territory_id))
      {:effective_on, date}, q ->
        where(q, [p], p.effective_from <= ^date and (is_nil(p.effective_to) or p.effective_to >= ^date))
      _, q -> q
    end)
  end

  def get_pricing_policy!(%Scope{} = scope, id) do
    PricingPolicy
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.id == ^id)
    |> Repo.one!()
  end

  def get_pricing_policy(%Scope{} = scope, id) do
    PricingPolicy
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.id == ^id)
    |> Repo.one()
  end

  def create_pricing_policy(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %PricingPolicy{}
    |> PricingPolicy.changeset(attrs)
    |> Repo.insert()
  end

  def update_pricing_policy(%PricingPolicy{} = policy, attrs) do
    policy
    |> PricingPolicy.changeset(attrs)
    |> Repo.update()
  end

  def delete_pricing_policy(%PricingPolicy{} = policy) do
    Repo.delete(policy)
  end

  def change_pricing_policy(%PricingPolicy{} = policy, attrs \\ %{}) do
    PricingPolicy.changeset(policy, attrs)
  end

  # Adjustments

  def list_pricing_adjustments(%Scope{} = scope, opts \\ []) do
    PricingAdjustment
    |> where([a], a.company_id == ^Scope.company_id!(scope))
    |> filter_adjustments(opts)
    |> order_by([a], a.priority)
    |> Repo.all()
  end

  defp filter_adjustments(query, opts) do
    Enum.reduce(opts, query, fn
      {:active, true}, q -> where(q, [a], a.active == true)
      {:adjustment_type, type}, q -> where(q, [a], a.adjustment_type == ^type)
      {:policy_id, id}, q -> where(q, [a], a.policy_id == ^id or is_nil(a.policy_id))
      _, q -> q
    end)
  end

  def get_pricing_adjustment!(%Scope{} = scope, id) do
    PricingAdjustment
    |> where([a], a.company_id == ^Scope.company_id!(scope) and a.id == ^id)
    |> Repo.one!()
  end

  def get_pricing_adjustment(%Scope{} = scope, id) do
    PricingAdjustment
    |> where([a], a.company_id == ^Scope.company_id!(scope) and a.id == ^id)
    |> Repo.one()
  end

  def create_pricing_adjustment(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %PricingAdjustment{}
    |> PricingAdjustment.changeset(attrs)
    |> Repo.insert()
  end

  def update_pricing_adjustment(%PricingAdjustment{} = adjustment, attrs) do
    adjustment
    |> PricingAdjustment.changeset(attrs)
    |> Repo.update()
  end

  def delete_pricing_adjustment(%PricingAdjustment{} = adjustment) do
    Repo.delete(adjustment)
  end

  def change_pricing_adjustment(%PricingAdjustment{} = adjustment, attrs \\ %{}) do
    PricingAdjustment.changeset(adjustment, attrs)
  end
end
