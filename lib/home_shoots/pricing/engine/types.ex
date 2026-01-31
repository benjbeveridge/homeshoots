defmodule HomeShoots.Pricing.Engine.Types do
  @moduledoc """
  Type definitions for the pricing engine.
  All types are structs with enforced keys for safety.
  """

  defmodule PricingRequest do
    @moduledoc """
    Request parameters for calculating a price.
    """
    @enforce_keys [:base_price, :booking_date]
    defstruct [
      :base_price,
      :booking_date,
      :shoot_date,
      :territory_id,
      :booking_mode,
      :property_location,
      :photographer_id,
      products: [],
      add_ons: [],
      travel_time_minutes: nil,
      has_adjacent_shoot: false,
      territory_type: :standard,
      current_time: nil
    ]

    @type booking_mode :: :specific_time | :time_of_day | :anytime | :anytime_after_date

    @type territory_type :: :standard | :extended | :far | :remote

    @type t :: %__MODULE__{
            base_price: Decimal.t(),
            booking_date: Date.t(),
            shoot_date: Date.t() | nil,
            territory_id: String.t() | nil,
            booking_mode: booking_mode() | nil,
            property_location: map() | nil,
            photographer_id: String.t() | nil,
            products: [map()],
            add_ons: [map()],
            travel_time_minutes: non_neg_integer() | nil,
            has_adjacent_shoot: boolean(),
            territory_type: territory_type(),
            current_time: DateTime.t() | nil
          }
  end

  defmodule Adjustment do
    @moduledoc """
    A single price adjustment to be applied.
    """
    @enforce_keys [:name, :type, :modifier_type, :modifier_value]
    defstruct [
      :name,
      :type,
      :modifier_type,
      :modifier_value,
      :description,
      :conditions,
      priority: 0,
      stackable: true,
      applied: false,
      amount: nil
    ]

    @type adjustment_type ::
            :lead_time
            | :flexibility
            | :territory_distance
            | :routing_efficiency
            | :profitability
            | :promotional
            | :custom

    @type modifier_type :: :flat | :percent

    @type t :: %__MODULE__{
            name: String.t(),
            type: adjustment_type(),
            modifier_type: modifier_type(),
            modifier_value: Decimal.t(),
            description: String.t() | nil,
            conditions: map() | nil,
            priority: integer(),
            stackable: boolean(),
            applied: boolean(),
            amount: Decimal.t() | nil
          }
  end

  defmodule PricingResult do
    @moduledoc """
    Result of price calculation with breakdown.
    """
    defstruct base_price: Decimal.new(0),
              subtotal: Decimal.new(0),
              adjustments_total: Decimal.new(0),
              final_price: Decimal.new(0),
              applied_adjustments: [],
              skipped_adjustments: [],
              profitability_check: nil,
              breakdown: %{}

    @type t :: %__MODULE__{
            base_price: Decimal.t(),
            subtotal: Decimal.t(),
            adjustments_total: Decimal.t(),
            final_price: Decimal.t(),
            applied_adjustments: [Adjustment.t()],
            skipped_adjustments: [Adjustment.t()],
            profitability_check: map() | nil,
            breakdown: map()
          }
  end

  defmodule PricingContext do
    @moduledoc """
    Context data for pricing calculations.
    Contains policies, adjustments, and configuration.
    """
    defstruct policies: [],
              adjustments: [],
              minimum_margin_percent: 25,
              photographer_costs: %{},
              current_time: nil

    @type t :: %__MODULE__{
            policies: [map()],
            adjustments: [Adjustment.t()],
            minimum_margin_percent: number(),
            photographer_costs: map(),
            current_time: DateTime.t() | nil
          }
  end
end
