# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     HomeShoots.Repo.insert!(%HomeShoots.SomeSchema{})

alias HomeShoots.Repo
alias HomeShoots.Accounts
alias HomeShoots.Accounts.{User, Photographer, Client}
alias HomeShoots.Scheduling
alias HomeShoots.Scheduling.{Territory, TerritoryFlag}
alias HomeShoots.Catalog
alias HomeShoots.Catalog.{Product, AddOn, ConditionalQuestion}
alias HomeShoots.Pricing
alias HomeShoots.Pricing.{PricingPolicy, PricingAdjustment}

IO.puts("Seeding database...")

# ============================================================================
# Create Admin User
# ============================================================================
IO.puts("Creating admin user...")

{:ok, admin_user} =
  Accounts.register_user(%{
    email: "admin@homeshoots.com",
    password: "adminpassword123",
    first_name: "Admin",
    last_name: "User",
    role: "admin"
  })

# Confirm the admin user immediately
admin_user
|> User.confirm_changeset()
|> Repo.update!()

IO.puts("  - Created admin: admin@homeshoots.com / adminpassword123")

# ============================================================================
# Create Territories
# ============================================================================
IO.puts("Creating territories...")

territories = [
  %{
    name: "Salt Lake City",
    slug: "salt-lake-city",
    description: "Salt Lake City metro area including Millcreek, Holladay, and Sugar House",
    center_lat: Decimal.new("40.7608"),
    center_lng: Decimal.new("-111.8910"),
    timezone: "America/Denver",
    is_far_territory: false,
    minimum_notice_hours: 24,
    sort_order: 1
  },
  %{
    name: "Sandy/Draper",
    slug: "sandy-draper",
    description: "Sandy, Draper, and South Jordan areas",
    center_lat: Decimal.new("40.5649"),
    center_lng: Decimal.new("-111.8590"),
    timezone: "America/Denver",
    is_far_territory: false,
    minimum_notice_hours: 24,
    sort_order: 2
  },
  %{
    name: "Provo/Orem",
    slug: "provo-orem",
    description: "Utah County - Provo, Orem, American Fork, Lehi",
    center_lat: Decimal.new("40.2338"),
    center_lng: Decimal.new("-111.6585"),
    timezone: "America/Denver",
    is_far_territory: false,
    is_extended: true,
    minimum_notice_hours: 48,
    sort_order: 3
  },
  %{
    name: "Park City",
    slug: "park-city",
    description: "Park City and Summit County",
    center_lat: Decimal.new("40.6461"),
    center_lng: Decimal.new("-111.4980"),
    timezone: "America/Denver",
    is_far_territory: true,
    minimum_notice_hours: 48,
    sort_order: 4
  },
  %{
    name: "Ogden",
    slug: "ogden",
    description: "Ogden, Layton, and Weber County",
    center_lat: Decimal.new("41.2230"),
    center_lng: Decimal.new("-111.9738"),
    timezone: "America/Denver",
    is_far_territory: true,
    minimum_notice_hours: 48,
    sort_order: 5
  },
  %{
    name: "Logan",
    slug: "logan",
    description: "Logan and Cache Valley",
    center_lat: Decimal.new("41.7370"),
    center_lng: Decimal.new("-111.8338"),
    timezone: "America/Denver",
    is_far_territory: true,
    is_remote: true,
    minimum_notice_hours: 72,
    sort_order: 6
  }
]

created_territories =
  Enum.map(territories, fn territory_attrs ->
    {:ok, territory} = Scheduling.create_territory(territory_attrs)
    IO.puts("  - Created territory: #{territory.name}")
    territory
  end)

# Create territory flags
park_city = Enum.find(created_territories, & &1.slug == "park-city")
logan = Enum.find(created_territories, & &1.slug == "logan")

{:ok, _} = Scheduling.create_territory_flag(%{
  territory_id: park_city.id,
  flag_type: "4x4_required",
  title: "4x4 Recommended",
  message: "Winter conditions may require 4-wheel drive or snow tires. Check road conditions before heading up.",
  severity: "warning"
})

{:ok, _} = Scheduling.create_territory_flag(%{
  territory_id: logan.id,
  flag_type: "permit_required",
  title: "FAA Drone Notification",
  message: "Logan-Cache Airport requires drone operators to check airspace restrictions.",
  severity: "info"
})

IO.puts("  - Created territory flags")

# ============================================================================
# Create Products
# ============================================================================
IO.puts("Creating products...")

products = [
  %{
    name: "Basic Photo Package",
    slug: "basic-photo",
    description: "25 professionally edited photos perfect for smaller properties",
    category: "photography",
    base_price: Decimal.new("149.00"),
    duration_minutes: 45,
    deliverable_count: 25,
    turnaround_hours: 24,
    sort_order: 1
  },
  %{
    name: "Standard Photo Package",
    slug: "standard-photo",
    description: "40 professionally edited photos ideal for most residential listings",
    category: "photography",
    base_price: Decimal.new("199.00"),
    duration_minutes: 60,
    deliverable_count: 40,
    turnaround_hours: 24,
    sort_order: 2
  },
  %{
    name: "Premium Photo Package",
    slug: "premium-photo",
    description: "60 professionally edited photos for luxury homes and large properties",
    category: "photography",
    base_price: Decimal.new("299.00"),
    duration_minutes: 90,
    deliverable_count: 60,
    turnaround_hours: 24,
    sort_order: 3
  },
  %{
    name: "Video Tour",
    slug: "video-tour",
    description: "2-3 minute cinematic property walkthrough video with music",
    category: "video",
    base_price: Decimal.new("299.00"),
    duration_minutes: 60,
    turnaround_hours: 48,
    sort_order: 4
  },
  %{
    name: "Drone Photography",
    slug: "drone-photo",
    description: "10 aerial photos showcasing property and surroundings",
    category: "drone",
    base_price: Decimal.new("149.00"),
    duration_minutes: 30,
    deliverable_count: 10,
    turnaround_hours: 24,
    sort_order: 5
  },
  %{
    name: "3D Virtual Tour",
    slug: "3d-tour",
    description: "Matterport 3D scan for immersive virtual property tours",
    category: "3d_tour",
    base_price: Decimal.new("249.00"),
    duration_minutes: 60,
    turnaround_hours: 48,
    sort_order: 6
  },
  %{
    name: "Virtual Staging (5 Photos)",
    slug: "virtual-staging-5",
    description: "Virtual furniture staging for up to 5 empty rooms",
    category: "virtual_staging",
    base_price: Decimal.new("150.00"),
    duration_minutes: 15,  # Minimal time for photo upload/coordination
    deliverable_count: 5,
    turnaround_hours: 48,
    sort_order: 7
  }
]

created_products =
  Enum.map(products, fn product_attrs ->
    {:ok, product} = Catalog.create_product(product_attrs)
    IO.puts("  - Created product: #{product.name}")
    product
  end)

# ============================================================================
# Create Add-ons
# ============================================================================
IO.puts("Creating add-ons...")

add_ons = [
  %{
    name: "Twilight Photography",
    slug: "twilight",
    description: "Stunning golden hour and dusk exterior shots",
    price: Decimal.new("75.00"),
    additional_duration: 45,
    is_upsell: true,
    upsell_conditions: %{
      "show_when_booking_after" => "14:00",
      "twilight_proximity_minutes" => 90
    }
  },
  %{
    name: "Additional 10 Photos",
    slug: "additional-photos-10",
    description: "Add 10 more edited photos to your package",
    price: Decimal.new("49.00"),
    additional_duration: 15
  },
  %{
    name: "Drone Video Add-on",
    slug: "drone-video",
    description: "Add aerial video clips to your video tour",
    price: Decimal.new("99.00"),
    additional_duration: 20
  },
  %{
    name: "Rush Delivery (Same Day)",
    slug: "rush-same-day",
    description: "Get your photos delivered same day by 9 PM",
    price: Decimal.new("99.00"),
    additional_duration: 0
  },
  %{
    name: "Floor Plan",
    slug: "floor-plan",
    description: "2D floor plan with room dimensions",
    price: Decimal.new("75.00"),
    additional_duration: 15
  },
  %{
    name: "Property Website",
    slug: "property-website",
    description: "Single property website with all media",
    price: Decimal.new("49.00"),
    additional_duration: 0
  }
]

created_add_ons =
  Enum.map(add_ons, fn add_on_attrs ->
    {:ok, add_on} = Catalog.create_add_on(add_on_attrs)
    IO.puts("  - Created add-on: #{add_on.name}")
    add_on
  end)

# ============================================================================
# Create Conditional Questions
# ============================================================================
IO.puts("Creating conditional questions...")

video_product = Enum.find(created_products, & &1.slug == "video-tour")
staging_product = Enum.find(created_products, & &1.slug == "virtual-staging-5")

questions = [
  %{
    product_id: video_product.id,
    question_text: "What style of video would you prefer?",
    question_type: "select",
    options: %{
      "choices" => [
        %{"value" => "cinematic", "label" => "Cinematic (dramatic, slow-paced)"},
        %{"value" => "lifestyle", "label" => "Lifestyle (warm, inviting)"},
        %{"value" => "modern", "label" => "Modern (fast-paced, energetic)"}
      ]
    },
    required: true,
    sort_order: 1
  },
  %{
    product_id: video_product.id,
    question_text: "Do you have any reference videos you'd like us to match?",
    help_text: "Share a YouTube or Vimeo link to a video style you like",
    question_type: "url",
    placeholder: "https://youtube.com/watch?v=...",
    required: false,
    sort_order: 2
  },
  %{
    product_id: staging_product.id,
    question_text: "What style of virtual staging would you prefer?",
    question_type: "select",
    options: %{
      "choices" => [
        %{"value" => "modern", "label" => "Modern/Contemporary"},
        %{"value" => "traditional", "label" => "Traditional"},
        %{"value" => "farmhouse", "label" => "Farmhouse"},
        %{"value" => "coastal", "label" => "Coastal/Beach"},
        %{"value" => "scandinavian", "label" => "Scandinavian/Minimalist"}
      ]
    },
    required: true,
    sort_order: 1
  },
  %{
    question_text: "Any special instructions for the photographer?",
    help_text: "Gate codes, parking instructions, pets, etc.",
    question_type: "textarea",
    placeholder: "Enter any special instructions here...",
    required: false,
    sort_order: 100
  }
]

Enum.each(questions, fn question_attrs ->
  {:ok, _} = Catalog.create_conditional_question(question_attrs)
end)

IO.puts("  - Created #{length(questions)} conditional questions")

# ============================================================================
# Create Photographers
# ============================================================================
IO.puts("Creating photographers...")

photographer_data = [
  %{
    email: "sarah@homeshoots.com",
    first_name: "Sarah",
    last_name: "Johnson",
    hourly_rate: Decimal.new("25.00"),
    per_mile_rate: Decimal.new("0.58"),
    vehicle_type: "suv",
    territories: ["salt-lake-city", "sandy-draper"]
  },
  %{
    email: "mike@homeshoots.com",
    first_name: "Mike",
    last_name: "Anderson",
    hourly_rate: Decimal.new("28.00"),
    per_mile_rate: Decimal.new("0.58"),
    vehicle_type: "truck",
    territories: ["salt-lake-city", "park-city", "ogden"]
  },
  %{
    email: "emily@homeshoots.com",
    first_name: "Emily",
    last_name: "Chen",
    hourly_rate: Decimal.new("25.00"),
    per_mile_rate: Decimal.new("0.58"),
    vehicle_type: "car",
    territories: ["provo-orem", "sandy-draper"]
  }
]

Enum.each(photographer_data, fn data ->
  # Create user
  {:ok, user} =
    Accounts.register_user(%{
      email: data.email,
      password: "photographer123",
      first_name: data.first_name,
      last_name: data.last_name,
      role: "photographer"
    })

  # Confirm user
  user |> User.confirm_changeset() |> Repo.update!()

  # Create photographer profile
  {:ok, photographer} =
    %Photographer{}
    |> Photographer.changeset(%{
      user_id: user.id,
      hourly_rate: data.hourly_rate,
      per_mile_rate: data.per_mile_rate,
      vehicle_type: data.vehicle_type,
      business_hours: Photographer.default_business_hours()
    })
    |> Repo.insert()

  # Assign territories
  Enum.each(data.territories, fn territory_slug ->
    territory = Enum.find(created_territories, & &1.slug == territory_slug)
    if territory do
      Scheduling.assign_photographer_to_territory(photographer.id, territory.id)
    end
  end)

  IO.puts("  - Created photographer: #{data.first_name} #{data.last_name}")
end)

# ============================================================================
# Create Sample Client
# ============================================================================
IO.puts("Creating sample client...")

{:ok, client_user} =
  Accounts.register_user(%{
    email: "client@example.com",
    password: "clientpassword123",
    first_name: "John",
    last_name: "Realtor",
    role: "client"
  })

client_user |> User.confirm_changeset() |> Repo.update!()

{:ok, _client} =
  %Client{}
  |> Client.changeset(%{
    user_id: client_user.id,
    company_name: "Premier Realty",
    license_number: "RE-123456"
  })
  |> Repo.insert()

IO.puts("  - Created client: client@example.com / clientpassword123")

# ============================================================================
# Create Pricing Policies and Adjustments
# ============================================================================
IO.puts("Creating pricing policies and adjustments...")

# Global default policy
{:ok, global_policy} =
  Pricing.create_pricing_policy(%{
    name: "Global Default",
    effective_from: ~D[2024-01-01],
    active: true
  })

# Lead time adjustments
lead_time_adjustments = [
  %{
    name: "Early Bird Discount (14+ days)",
    adjustment_type: "lead_time",
    conditions: %{"min_days" => 14, "max_days" => nil},
    modifier_type: "flat",
    modifier_value: Decimal.new("-25.00"),
    priority: 10,
    description: "Book 2+ weeks ahead and save $25"
  },
  %{
    name: "Advance Booking Discount (7-13 days)",
    adjustment_type: "lead_time",
    conditions: %{"min_days" => 7, "max_days" => 13},
    modifier_type: "flat",
    modifier_value: Decimal.new("-15.00"),
    priority: 10,
    description: "Book 1-2 weeks ahead and save $15"
  },
  %{
    name: "Short Notice Fee (2-3 days)",
    adjustment_type: "lead_time",
    conditions: %{"min_days" => 2, "max_days" => 3},
    modifier_type: "flat",
    modifier_value: Decimal.new("25.00"),
    priority: 10,
    description: "Short notice booking fee"
  },
  %{
    name: "Same/Next Day Rush Fee",
    adjustment_type: "lead_time",
    conditions: %{"min_days" => 0, "max_days" => 1},
    modifier_type: "flat",
    modifier_value: Decimal.new("50.00"),
    priority: 10,
    description: "Same or next day booking rush fee"
  }
]

# Flexibility adjustments
flexibility_adjustments = [
  %{
    name: "Maximum Flexibility Discount",
    adjustment_type: "flexibility",
    conditions: %{"booking_mode" => "anytime_after_date"},
    modifier_type: "flat",
    modifier_value: Decimal.new("-35.00"),
    priority: 20,
    description: "Save $35 with maximum scheduling flexibility"
  },
  %{
    name: "Anytime Discount",
    adjustment_type: "flexibility",
    conditions: %{"booking_mode" => "anytime"},
    modifier_type: "flat",
    modifier_value: Decimal.new("-25.00"),
    priority: 20,
    description: "Save $25 with flexible same-day timing"
  },
  %{
    name: "Time Range Discount",
    adjustment_type: "flexibility",
    conditions: %{"booking_mode" => "time_of_day"},
    modifier_type: "flat",
    modifier_value: Decimal.new("-15.00"),
    priority: 20,
    description: "Save $15 with morning/afternoon flexibility"
  }
]

# Territory adjustments
territory_adjustments = [
  %{
    name: "Extended Territory Fee",
    adjustment_type: "territory_distance",
    conditions: %{"territory_type" => "extended"},
    modifier_type: "flat",
    modifier_value: Decimal.new("25.00"),
    priority: 30,
    description: "Extended travel area service fee"
  },
  %{
    name: "Far Territory Fee",
    adjustment_type: "territory_distance",
    conditions: %{"territory_type" => "far"},
    modifier_type: "flat",
    modifier_value: Decimal.new("50.00"),
    priority: 30,
    description: "Far travel area service fee"
  },
  %{
    name: "Remote Territory Fee",
    adjustment_type: "territory_distance",
    conditions: %{"territory_type" => "remote"},
    modifier_type: "flat",
    modifier_value: Decimal.new("75.00"),
    priority: 30,
    description: "Remote area service fee"
  }
]

# Efficiency adjustments
efficiency_adjustments = [
  %{
    name: "Route Efficiency Discount",
    adjustment_type: "routing_efficiency",
    conditions: %{"travel_time_minutes" => %{"max" => 15}, "has_adjacent_shoot" => true},
    modifier_type: "flat",
    modifier_value: Decimal.new("-20.00"),
    priority: 25,
    description: "Discount for efficient route scheduling"
  }
]

# Profitability guardrail
profitability_adjustment = %{
  name: "Minimum Profitability Guardrail",
  adjustment_type: "profitability",
  conditions: %{"minimum_margin" => 25},
  modifier_type: "flat",
  modifier_value: Decimal.new("0.00"),
  priority: 100,
  description: "Ensures minimum profitability is maintained"
}

all_adjustments =
  lead_time_adjustments ++
  flexibility_adjustments ++
  territory_adjustments ++
  efficiency_adjustments ++
  [profitability_adjustment]

Enum.each(all_adjustments, fn adj_attrs ->
  {:ok, _} = Pricing.create_pricing_adjustment(Map.put(adj_attrs, :policy_id, global_policy.id))
end)

IO.puts("  - Created #{length(all_adjustments)} pricing adjustments")

# ============================================================================
# Summary
# ============================================================================
IO.puts("")
IO.puts("=" |> String.duplicate(60))
IO.puts("SEED COMPLETE!")
IO.puts("=" |> String.duplicate(60))
IO.puts("")
IO.puts("Test Accounts:")
IO.puts("  Admin:        admin@homeshoots.com / adminpassword123")
IO.puts("  Photographer: sarah@homeshoots.com / photographer123")
IO.puts("  Client:       client@example.com / clientpassword123")
IO.puts("")
IO.puts("Created:")
IO.puts("  - #{length(created_territories)} territories")
IO.puts("  - #{length(created_products)} products")
IO.puts("  - #{length(created_add_ons)} add-ons")
IO.puts("  - #{length(photographer_data)} photographers")
IO.puts("  - #{length(all_adjustments)} pricing adjustments")
IO.puts("")
