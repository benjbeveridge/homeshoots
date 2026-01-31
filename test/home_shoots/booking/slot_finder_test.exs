defmodule HomeShoots.Booking.SlotFinderTest do
  use HomeShoots.DataCase, async: false

  alias HomeShoots.Booking.SlotFinder
  alias HomeShoots.Scheduling
  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  import HomeShoots.AccountsFixtures, only: [company_fixture: 0]

  describe "find_slots/1" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      # Create a territory
      {:ok, territory} =
        Scheduling.create_territory(scope, %{
          name: "Test Territory",
          slug: "test-territory-#{suffix}",
          center_lat: Decimal.new("37.7749"),
          center_lng: Decimal.new("-122.4194"),
          radius_miles: Decimal.new("10"),
          active: true
        })

      # Create a photographer
      {:ok, user} =
        Accounts.register_user(%{
          email: "photographer#{suffix}@example.com",
          first_name: "Test",
          last_name: "Photographer",
          company_id: company.id
        })

      {:ok, photographer} =
        Accounts.create_photographer(scope, user, %{
          hourly_rate: Decimal.new("50.00"),
          per_mile_rate: Decimal.new("0.58"),
          max_daily_shoots: 8
        })

      # Assign photographer to territory
      {:ok, _} = Scheduling.assign_photographer_to_territory(scope, photographer.id, territory.id)

      %{scope: scope, company: company, territory: territory, photographer: photographer}
    end

    test "returns available slots for a valid request", %{territory: territory} do
      params = %{
        date: Date.add(Date.utc_today(), 7),
        territory_id: territory.id,
        duration_minutes: 60,
        booking_mode: :specific_time
      }

      assert {:ok, result} = SlotFinder.find_slots(params)
      assert is_list(result.slots)
    end

    test "returns error for non-existent territory" do
      params = %{
        date: Date.add(Date.utc_today(), 7),
        territory_id: Ecto.UUID.generate(),
        duration_minutes: 60,
        booking_mode: :specific_time
      }

      assert {:error, :territory_not_found} = SlotFinder.find_slots(params)
    end

    test "returns error when no photographers are available", %{scope: scope} do
      suffix = System.unique_integer([:positive])
      # Create territory without photographers
      {:ok, empty_territory} =
        Scheduling.create_territory(scope, %{
          name: "Empty Territory",
          slug: "empty-territory-#{suffix}",
          center_lat: Decimal.new("40.7128"),
          center_lng: Decimal.new("-74.0060"),
          radius_miles: Decimal.new("10"),
          active: true
        })

      params = %{
        date: Date.add(Date.utc_today(), 7),
        territory_id: empty_territory.id,
        duration_minutes: 60,
        booking_mode: :specific_time
      }

      assert {:error, :no_photographers_available} = SlotFinder.find_slots(params)
    end
  end

  describe "find_availability_summary/2" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, territory} =
        Scheduling.create_territory(scope, %{
          name: "Summary Territory",
          slug: "summary-territory-#{suffix}",
          center_lat: Decimal.new("37.7749"),
          center_lng: Decimal.new("-122.4194"),
          radius_miles: Decimal.new("10"),
          active: true
        })

      {:ok, user} =
        Accounts.register_user(%{
          email: "photographer#{suffix}@example.com",
          first_name: "Test",
          last_name: "Photographer2",
          company_id: company.id
        })

      {:ok, photographer} =
        Accounts.create_photographer(scope, user, %{
          hourly_rate: Decimal.new("50.00"),
          per_mile_rate: Decimal.new("0.58"),
          max_daily_shoots: 8
        })

      {:ok, _} = Scheduling.assign_photographer_to_territory(scope, photographer.id, territory.id)

      %{territory: territory}
    end

    test "returns slot counts for multiple dates", %{territory: territory} do
      params = %{
        territory_id: territory.id,
        duration_minutes: 60,
        booking_mode: :specific_time
      }

      today = Date.utc_today()
      dates = [Date.add(today, 7), Date.add(today, 8), Date.add(today, 9)]

      assert {:ok, summary} = SlotFinder.find_availability_summary(params, dates)
      assert map_size(summary) == 3
      assert Enum.all?(summary, fn {date, count} -> is_struct(date, Date) and is_integer(count) end)
    end
  end

  describe "validate_slot_available/1" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, territory} =
        Scheduling.create_territory(scope, %{
          name: "Validate Territory",
          slug: "validate-territory-#{suffix}",
          center_lat: Decimal.new("37.7749"),
          center_lng: Decimal.new("-122.4194"),
          radius_miles: Decimal.new("10"),
          active: true
        })

      {:ok, user} =
        Accounts.register_user(%{
          email: "photographer#{suffix}@example.com",
          first_name: "Test",
          last_name: "Photographer3",
          company_id: company.id
        })

      {:ok, photographer} =
        Accounts.create_photographer(scope, user, %{
          hourly_rate: Decimal.new("50.00"),
          per_mile_rate: Decimal.new("0.58"),
          max_daily_shoots: 8
        })

      {:ok, _} = Scheduling.assign_photographer_to_territory(scope, photographer.id, territory.id)

      %{territory: territory, photographer: photographer}
    end

    test "validates that a slot is available", %{territory: territory, photographer: photographer} do
      date = Date.add(Date.utc_today(), 7)

      # First find available slots
      find_params = %{
        date: date,
        territory_id: territory.id,
        duration_minutes: 60,
        booking_mode: :specific_time
      }

      {:ok, result} = SlotFinder.find_slots(find_params)

      if Enum.any?(result.slots) do
        slot = hd(result.slots)

        validate_params = %{
          date: date,
          territory_id: territory.id,
          duration_minutes: 60,
          booking_mode: :specific_time,
          photographer_id: photographer.id,
          start_time: slot.start_time
        }

        # Slot should be available
        assert :ok = SlotFinder.validate_slot_available(validate_params)
      end
    end

    test "returns error for invalid slot", %{territory: territory, photographer: photographer} do
      params = %{
        date: Date.add(Date.utc_today(), 7),
        territory_id: territory.id,
        duration_minutes: 60,
        booking_mode: :specific_time,
        photographer_id: photographer.id,
        start_time: ~T[03:00:00]  # 3 AM - outside business hours
      }

      assert {:error, :slot_no_longer_available} = SlotFinder.validate_slot_available(params)
    end
  end
end
