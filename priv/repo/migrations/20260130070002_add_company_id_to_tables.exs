defmodule HomeShoots.Repo.Migrations.AddCompanyIdToTables do
  use Ecto.Migration

  @moduledoc """
  Multi-tenancy migration: adds company_id foreign key to all tenant-scoped tables.

  Strategy:
  1. Create a "Default Company" for existing data
  2. Add nullable company_id columns
  3. Backfill existing records with default company
  4. Make company_id NOT NULL
  5. Drop unique constraints that should be company-scoped
  6. Re-add constraints as company-scoped unique indexes
  """

  def up do
    # 1. Create a default company for existing data
    default_company_id = Ecto.UUID.generate()

    execute """
    INSERT INTO companies (id, name, slug, subdomain, active, subscription_status, inserted_at, updated_at)
    VALUES ('#{default_company_id}', 'Default Company', 'default', 'default', true, 'active', NOW(), NOW())
    """

    # 2. Add company_id to users table
    alter table(:users) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    # Backfill users
    execute "UPDATE users SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    # Make NOT NULL
    alter table(:users) do
      modify :company_id, :binary_id, null: false
    end

    create index(:users, [:company_id])

    # 3. Add company_id to photographers table
    alter table(:photographers) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE photographers SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:photographers) do
      modify :company_id, :binary_id, null: false
    end

    create index(:photographers, [:company_id])

    # 4. Add company_id to clients table
    alter table(:clients) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE clients SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:clients) do
      modify :company_id, :binary_id, null: false
    end

    create index(:clients, [:company_id])

    # 5. Add company_id to territories table
    alter table(:territories) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE territories SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:territories) do
      modify :company_id, :binary_id, null: false
    end

    # Drop old unique constraints and create company-scoped ones
    drop unique_index(:territories, [:name])
    drop unique_index(:territories, [:slug])
    create unique_index(:territories, [:company_id, :name])
    create unique_index(:territories, [:company_id, :slug])
    create index(:territories, [:company_id])

    # 6. Add company_id to territory_flags table
    alter table(:territory_flags) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE territory_flags SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:territory_flags) do
      modify :company_id, :binary_id, null: false
    end

    create index(:territory_flags, [:company_id])

    # 7. Add company_id to products table
    alter table(:products) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE products SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:products) do
      modify :company_id, :binary_id, null: false
    end

    # Products slug should be unique per company
    drop_if_exists unique_index(:products, [:slug])
    create unique_index(:products, [:company_id, :slug])
    create index(:products, [:company_id])

    # 8. Add company_id to add_ons table
    alter table(:add_ons) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE add_ons SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:add_ons) do
      modify :company_id, :binary_id, null: false
    end

    # Add-ons slug should be unique per company
    drop_if_exists unique_index(:add_ons, [:slug])
    create unique_index(:add_ons, [:company_id, :slug])
    create index(:add_ons, [:company_id])

    # 9. Add company_id to product_territory_rules table
    alter table(:product_territory_rules) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE product_territory_rules SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:product_territory_rules) do
      modify :company_id, :binary_id, null: false
    end

    create index(:product_territory_rules, [:company_id])

    # 10. Add company_id to conditional_questions table
    alter table(:conditional_questions) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE conditional_questions SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:conditional_questions) do
      modify :company_id, :binary_id, null: false
    end

    create index(:conditional_questions, [:company_id])

    # 11. Add company_id to pricing_policies table
    alter table(:pricing_policies) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE pricing_policies SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:pricing_policies) do
      modify :company_id, :binary_id, null: false
    end

    create index(:pricing_policies, [:company_id])

    # 12. Add company_id to pricing_adjustments table
    alter table(:pricing_adjustments) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE pricing_adjustments SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:pricing_adjustments) do
      modify :company_id, :binary_id, null: false
    end

    create index(:pricing_adjustments, [:company_id])

    # 13. Add company_id to orders table
    alter table(:orders) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE orders SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:orders) do
      modify :company_id, :binary_id, null: false
    end

    # Order number should be unique per company
    drop unique_index(:orders, [:order_number])
    create unique_index(:orders, [:company_id, :order_number])
    create index(:orders, [:company_id])

    # 14. Add company_id to order_items table
    alter table(:order_items) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE order_items SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:order_items) do
      modify :company_id, :binary_id, null: false
    end

    create index(:order_items, [:company_id])

    # 15. Add company_id to question_responses table
    alter table(:question_responses) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE question_responses SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:question_responses) do
      modify :company_id, :binary_id, null: false
    end

    create index(:question_responses, [:company_id])

    # 16. Add company_id to shoots table
    alter table(:shoots) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE shoots SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:shoots) do
      modify :company_id, :binary_id, null: false
    end

    create index(:shoots, [:company_id])

    # 17. Add company_id to assignments table
    alter table(:assignments) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE assignments SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:assignments) do
      modify :company_id, :binary_id, null: false
    end

    create index(:assignments, [:company_id])

    # 18. Add company_id to availability_cache table
    alter table(:availability_cache) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE availability_cache SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:availability_cache) do
      modify :company_id, :binary_id, null: false
    end

    create index(:availability_cache, [:company_id])

    # 19. Add company_id to mileage_logs table
    alter table(:mileage_logs) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE mileage_logs SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:mileage_logs) do
      modify :company_id, :binary_id, null: false
    end

    create index(:mileage_logs, [:company_id])

    # 20. Add company_id to photographer_territories table
    alter table(:photographer_territories) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE photographer_territories SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:photographer_territories) do
      modify :company_id, :binary_id, null: false
    end

    create index(:photographer_territories, [:company_id])

    # 21. Add company_id to audit_events table (if it exists and needs scoping)
    alter table(:audit_events) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :restrict)
    end

    execute "UPDATE audit_events SET company_id = '#{default_company_id}' WHERE company_id IS NULL"

    alter table(:audit_events) do
      modify :company_id, :binary_id, null: false
    end

    create index(:audit_events, [:company_id])
  end

  def down do
    # Remove company_id from all tables (reverse order)
    tables = [
      :audit_events,
      :photographer_territories,
      :mileage_logs,
      :availability_cache,
      :assignments,
      :shoots,
      :question_responses,
      :order_items,
      :pricing_adjustments,
      :pricing_policies,
      :conditional_questions,
      :product_territory_rules,
      :add_ons,
      :products,
      :territory_flags,
      :territories,
      :clients,
      :photographers,
      :users
    ]

    for table <- tables do
      drop_if_exists index(table, [:company_id])

      alter table(table) do
        remove :company_id
      end
    end

    # Restore original unique indexes
    # Orders
    drop_if_exists unique_index(:orders, [:company_id, :order_number])
    create unique_index(:orders, [:order_number])

    # Territories
    drop_if_exists unique_index(:territories, [:company_id, :name])
    drop_if_exists unique_index(:territories, [:company_id, :slug])
    create unique_index(:territories, [:name])
    create unique_index(:territories, [:slug])

    # Products
    drop_if_exists unique_index(:products, [:company_id, :slug])
    create unique_index(:products, [:slug])

    # Add-ons
    drop_if_exists unique_index(:add_ons, [:company_id, :slug])
    create unique_index(:add_ons, [:slug])

    # Delete the default company
    execute "DELETE FROM companies WHERE slug = 'default'"
  end
end
