defmodule HomeShoots.Catalog do
  @moduledoc """
  The Catalog context.
  Manages products, add-ons, and conditional questions.
  All operations are scoped to a company for multi-tenancy.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.Scope

  alias HomeShoots.Catalog.{
    Product,
    AddOn,
    ProductTerritoryRule,
    ConditionalQuestion
  }

  # Products

  def list_products(%Scope{} = scope, opts \\ []) do
    Product
    |> where([p], p.company_id == ^Scope.company_id!(scope))
    |> filter_products(opts)
    |> order_by([p], p.sort_order)
    |> Repo.all()
  end

  defp filter_products(query, opts) do
    Enum.reduce(opts, query, fn
      {:active, true}, q -> where(q, [p], p.active == true)
      {:category, cat}, q -> where(q, [p], p.category == ^cat)
      _, q -> q
    end)
  end

  def get_product!(%Scope{} = scope, id) do
    Product
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.id == ^id)
    |> Repo.one!()
  end

  def get_product(%Scope{} = scope, id) do
    Product
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.id == ^id)
    |> Repo.one()
  end

  def get_product_by_slug(%Scope{} = scope, slug) do
    Product
    |> where([p], p.company_id == ^Scope.company_id!(scope) and p.slug == ^slug)
    |> Repo.one()
  end

  def create_product(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %Product{}
    |> Product.changeset(attrs)
    |> Repo.insert()
  end

  def update_product(%Product{} = product, attrs) do
    product
    |> Product.changeset(attrs)
    |> Repo.update()
  end

  def delete_product(%Product{} = product) do
    Repo.delete(product)
  end

  def change_product(%Product{} = product, attrs \\ %{}) do
    Product.changeset(product, attrs)
  end

  # Add-ons

  def list_add_ons(%Scope{} = scope, opts \\ []) do
    AddOn
    |> where([a], a.company_id == ^Scope.company_id!(scope))
    |> filter_add_ons(opts)
    |> order_by([a], a.sort_order)
    |> Repo.all()
  end

  defp filter_add_ons(query, opts) do
    Enum.reduce(opts, query, fn
      {:active, true}, q -> where(q, [a], a.active == true)
      {:product_id, nil}, q -> where(q, [a], is_nil(a.product_id))
      {:product_id, id}, q -> where(q, [a], a.product_id == ^id or is_nil(a.product_id))
      {:is_upsell, val}, q -> where(q, [a], a.is_upsell == ^val)
      _, q -> q
    end)
  end

  def get_add_on!(%Scope{} = scope, id) do
    AddOn
    |> where([a], a.company_id == ^Scope.company_id!(scope) and a.id == ^id)
    |> Repo.one!()
  end

  def get_add_on(%Scope{} = scope, id) do
    AddOn
    |> where([a], a.company_id == ^Scope.company_id!(scope) and a.id == ^id)
    |> Repo.one()
  end

  def get_add_on_by_slug(%Scope{} = scope, slug) do
    AddOn
    |> where([a], a.company_id == ^Scope.company_id!(scope) and a.slug == ^slug)
    |> Repo.one()
  end

  def create_add_on(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %AddOn{}
    |> AddOn.changeset(attrs)
    |> Repo.insert()
  end

  def update_add_on(%AddOn{} = add_on, attrs) do
    add_on
    |> AddOn.changeset(attrs)
    |> Repo.update()
  end

  def delete_add_on(%AddOn{} = add_on) do
    Repo.delete(add_on)
  end

  def change_add_on(%AddOn{} = add_on, attrs \\ %{}) do
    AddOn.changeset(add_on, attrs)
  end

  # Product Territory Rules

  def get_product_territory_rule(%Scope{} = scope, product_id, territory_id) do
    ProductTerritoryRule
    |> where([r], r.company_id == ^Scope.company_id!(scope))
    |> where([r], r.product_id == ^product_id and r.territory_id == ^territory_id)
    |> Repo.one()
  end

  def create_product_territory_rule(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %ProductTerritoryRule{}
    |> ProductTerritoryRule.changeset(attrs)
    |> Repo.insert()
  end

  def update_product_territory_rule(%ProductTerritoryRule{} = rule, attrs) do
    rule
    |> ProductTerritoryRule.changeset(attrs)
    |> Repo.update()
  end

  # Conditional Questions

  def list_questions_for_products(%Scope{} = scope, product_ids) do
    ConditionalQuestion
    |> where([q], q.company_id == ^Scope.company_id!(scope))
    |> where([q], q.product_id in ^product_ids or is_nil(q.product_id))
    |> where([q], q.active == true)
    |> order_by([q], q.sort_order)
    |> Repo.all()
  end

  def list_questions_for_add_ons(%Scope{} = scope, add_on_ids) do
    ConditionalQuestion
    |> where([q], q.company_id == ^Scope.company_id!(scope))
    |> where([q], q.add_on_id in ^add_on_ids)
    |> where([q], q.active == true)
    |> order_by([q], q.sort_order)
    |> Repo.all()
  end

  def create_conditional_question(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %ConditionalQuestion{}
    |> ConditionalQuestion.changeset(attrs)
    |> Repo.insert()
  end

  def update_conditional_question(%ConditionalQuestion{} = question, attrs) do
    question
    |> ConditionalQuestion.changeset(attrs)
    |> Repo.update()
  end
end
