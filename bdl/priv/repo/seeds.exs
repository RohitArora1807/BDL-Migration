# Run with: mix run priv/repo/seeds.exs

alias Bdl.Properties.Property

properties = [
  %{
    title: "441 Kensington Ave",
    city: "Morgantown",
    state: "WV",
    price: 62_200,
    beds: 2,
    baths: 1,
    sqft: 672,
    image_url: "https://images.unsplash.com/photo-1512917774080-9991f1c4c750?w=800&q=80",
    bidding_status: "Live Bidding",
    bidding_end_at: ~U[2026-07-02 23:59:00Z],
    is_featured: true,
    listing_type: "proxy",
    status: "active"
  },
  %{
    title: "312 Maple Street",
    city: "Pittsburgh",
    state: "PA",
    price: 189_000,
    beds: 3,
    baths: 2,
    sqft: 1_480,
    image_url: "https://images.unsplash.com/photo-1568605114967-8130f3a36994?w=800&q=80",
    bidding_status: "Live Bidding",
    bidding_end_at: ~U[2026-06-27 23:59:00Z],
    is_featured: true,
    listing_type: "proxy",
    status: "active"
  },
  %{
    title: "87 Oakwood Court",
    city: "Columbus",
    state: "OH",
    price: 324_000,
    beds: 4,
    baths: 2,
    sqft: 2_100,
    image_url: "https://images.unsplash.com/photo-1570129477492-45c003edd2be?w=800&q=80",
    bidding_status: "Live Bidding",
    bidding_end_at: ~U[2026-07-14 23:59:00Z],
    is_featured: true,
    listing_type: "flex_bid",
    status: "active"
  },
  %{
    title: "1204 River Bend Blvd",
    city: "Louisville",
    state: "KY",
    price: 445_000,
    beds: 5,
    baths: 3,
    sqft: 3_400,
    image_url: "https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?w=800&q=80",
    bidding_status: "Live Bidding",
    bidding_end_at: ~U[2026-07-10 23:59:00Z],
    is_featured: false,
    listing_type: "proxy",
    status: "active"
  },
  %{
    title: "29 Birchwood Lane",
    city: "Lexington",
    state: "KY",
    price: 115_500,
    beds: 3,
    baths: 1,
    sqft: 1_050,
    image_url: "https://images.unsplash.com/photo-1564013799919-ab600027ffc6?w=800&q=80",
    bidding_status: "Sold",
    bidding_end_at: nil,
    is_featured: false,
    listing_type: "proxy",
    status: "active"
  }
]

Enum.each(properties, fn attrs ->
  case Ash.create(Property, attrs, action: :seed) do
    {:ok, p} -> IO.puts("  Seeded: #{p.title}")
    {:error, err} -> IO.puts("  Failed: #{inspect(err)}")
  end
end)

IO.puts("Done seeding properties.")
