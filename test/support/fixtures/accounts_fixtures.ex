defmodule HomeShoots.AccountsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `HomeShoots.Accounts` context.
  """

  import Ecto.Query

  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  def unique_user_email, do: "user#{System.unique_integer()}@example.com"
  def valid_user_password, do: "hello world!"

  def valid_user_attributes(attrs \\ %{}) do
    # Ensure company_id is provided
    attrs = ensure_company_id(attrs)

    Enum.into(attrs, %{
      email: unique_user_email(),
      first_name: "Test",
      last_name: "User"
    })
  end

  def valid_user_attributes_with_password(attrs \\ %{}) do
    attrs
    |> valid_user_attributes()
    |> Map.put(:password, valid_user_password())
  end

  defp ensure_company_id(attrs) when is_list(attrs) do
    ensure_company_id(Map.new(attrs))
  end

  defp ensure_company_id(attrs) when is_map(attrs) do
    if Map.has_key?(attrs, :company_id) do
      attrs
    else
      company = company_fixture()
      Map.put(attrs, :company_id, company.id)
    end
  end

  def company_fixture(attrs \\ %{}) do
    unique_id = System.unique_integer([:positive])

    company_attrs =
      Enum.into(attrs, %{
        name: "Test Company #{unique_id}",
        slug: "test-company-#{unique_id}"
      })

    {:ok, company} = Accounts.create_company(company_attrs)
    company
  end

  def unconfirmed_user_fixture(attrs \\ %{}) do
    {:ok, user} =
      attrs
      |> valid_user_attributes()
      |> Accounts.register_user()

    user
  end

  def user_fixture(attrs \\ %{}) do
    user = unconfirmed_user_fixture(attrs)

    token =
      extract_user_token(fn url ->
        Accounts.deliver_login_instructions(user, url)
      end)

    {:ok, {user, _expired_tokens}} =
      Accounts.login_user_by_magic_link(token)

    user
  end

  def user_scope_fixture do
    user = user_fixture()
    user_scope_fixture(user)
  end

  def user_scope_fixture(user) do
    Scope.for_user(user)
  end

  def set_password(user) do
    {:ok, {user, _expired_tokens}} =
      Accounts.update_user_password(user, %{password: valid_user_password()})

    user
  end

  def extract_user_token(fun) do
    {:ok, captured_email} = fun.(&"[TOKEN]#{&1}[TOKEN]")
    [_, token | _] = String.split(captured_email.text_body, "[TOKEN]")
    token
  end

  def override_token_authenticated_at(token, authenticated_at) when is_binary(token) do
    HomeShoots.Repo.update_all(
      from(t in Accounts.UserToken,
        where: t.token == ^token
      ),
      set: [authenticated_at: authenticated_at]
    )
  end

  def generate_user_magic_link_token(user) do
    {encoded_token, user_token} = Accounts.UserToken.build_email_token(user, "login")
    HomeShoots.Repo.insert!(user_token)
    {encoded_token, user_token.token}
  end

  def offset_user_token(token, amount_to_add, unit) do
    dt = DateTime.add(DateTime.utc_now(:second), amount_to_add, unit)

    HomeShoots.Repo.update_all(
      from(ut in Accounts.UserToken, where: ut.token == ^token),
      set: [inserted_at: dt, authenticated_at: dt]
    )
  end
end
