defmodule PropertyLive.Properties do
  @moduledoc """
  Context module — the single boundary between LiveViews and property data.

  LiveViews NEVER access raw data directly. They call functions here.
  This is the industrial pattern: if we swap hardcoded data for a real DB
  in Phase 3, only this file changes. All LiveViews stay the same.

  Context = the "service layer" in other frameworks.
  """

  alias PropertyLive.Properties.Property

  # ---------------------------------------------------------------------------
  # Hardcoded seed data — replaces a DB for Phase 2 learning
  # In Phase 3: replace @properties with Repo.all(Property) queries
  # ---------------------------------------------------------------------------

  @properties [
    %Property{
      id: "1",
      title: "Modern Downtown Apartment",
      price: 450_000,
      bedrooms: 2,
      bathrooms: 2,
      area_sqft: 1_200,
      location: "Downtown, New York",
      type: :apartment,
      status: :available,
      description:
        "A sleek modern apartment in the heart of downtown with stunning city views, floor-to-ceiling windows, and an open-plan kitchen."
    },
    %Property{
      id: "2",
      title: "Suburban Family House",
      price: 680_000,
      bedrooms: 4,
      bathrooms: 3,
      area_sqft: 2_800,
      location: "Westfield, New Jersey",
      type: :house,
      status: :available,
      description:
        "Spacious family home on a quiet tree-lined street. Large backyard, two-car garage, and top-rated school district."
    },
    %Property{
      id: "3",
      title: "Luxury Penthouse Condo",
      price: 1_200_000,
      bedrooms: 3,
      bathrooms: 3,
      area_sqft: 2_100,
      location: "Midtown, New York",
      type: :condo,
      status: :pending,
      description:
        "Iconic penthouse with 360-degree views of Manhattan. Private rooftop terrace, concierge service, and private elevator access."
    },
    %Property{
      id: "4",
      title: "Cozy Studio Apartment",
      price: 225_000,
      bedrooms: 0,
      bathrooms: 1,
      area_sqft: 520,
      location: "Brooklyn, New York",
      type: :apartment,
      status: :available,
      description:
        "Efficient and well-designed studio in a vibrant neighborhood. Perfect for young professionals. Steps from the subway."
    },
    %Property{
      id: "5",
      title: "Lakeside Townhouse",
      price: 520_000,
      bedrooms: 3,
      bathrooms: 2,
      area_sqft: 1_900,
      location: "Lake George, New York",
      type: :townhouse,
      status: :sold,
      description:
        "Beautiful townhouse with direct lake access and private dock. Wrap-around porch and updated kitchen."
    },
    %Property{
      id: "6",
      title: "Urban Loft Condo",
      price: 380_000,
      bedrooms: 1,
      bathrooms: 1,
      area_sqft: 950,
      location: "SoHo, New York",
      type: :condo,
      status: :available,
      description:
        "Exposed brick loft with original hardwood floors and 14-foot ceilings. In the heart of SoHo's art and dining district."
    },
    %Property{
      id: "7",
      title: "Countryside Villa",
      price: 890_000,
      bedrooms: 5,
      bathrooms: 4,
      area_sqft: 4_200,
      location: "Hamptons, New York",
      type: :villa,
      status: :pending,
      description:
        "Grand Hamptons villa on 1.5 acres with heated pool, tennis court, and chef's kitchen. Minutes from the beach."
    },
    %Property{
      id: "8",
      title: "Beach Cottage",
      price: 750_000,
      bedrooms: 3,
      bathrooms: 2,
      area_sqft: 1_600,
      location: "Montauk, New York",
      type: :house,
      status: :available,
      description:
        "Charming beach cottage with ocean views from every room. Updated interiors with original cottage character intact."
    }
  ]

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc "Returns all properties, unfiltered."
  @spec list_properties() :: [Property.t()]
  def list_properties, do: @properties

  @doc """
  Returns properties filtered by search term, type, and/or status.

  Filters is a map with optional string keys: "search", "type", "status".
  Empty string or missing key = no filter applied for that field.

  ## Examples

      list_properties(%{"search" => "brooklyn", "type" => "apartment", "status" => ""})
  """
  @spec list_properties(map()) :: [Property.t()]
  def list_properties(filters) when is_map(filters) do
    @properties
    |> apply_search(Map.get(filters, "search", ""))
    |> apply_type_filter(Map.get(filters, "type", ""))
    |> apply_status_filter(Map.get(filters, "status", ""))
  end

  @doc """
  Returns a single property by id. Raises ArgumentError if not found.
  Matches Ecto's Repo.get!/2 convention — LiveViews can expect an exception
  for invalid IDs and handle it at the router level.
  """
  @spec get_property!(String.t()) :: Property.t()
  def get_property!(id) do
    Enum.find(@properties, &(&1.id == id)) ||
      raise ArgumentError, "Property with id=#{inspect(id)} not found"
  end

  @doc "Returns aggregate stats used on the dashboard."
  @spec stats() :: %{total: integer(), available: integer(), pending: integer(), sold: integer()}
  def stats do
    %{
      total: length(@properties),
      available: Enum.count(@properties, &(&1.status == :available)),
      pending: Enum.count(@properties, &(&1.status == :pending)),
      sold: Enum.count(@properties, &(&1.status == :sold))
    }
  end

  @doc "Returns the 3 most recently available properties for the dashboard featured section."
  @spec featured_properties() :: [Property.t()]
  def featured_properties do
    @properties
    |> Enum.filter(&(&1.status == :available))
    |> Enum.take(3)
  end

  # ---------------------------------------------------------------------------
  # Private filter helpers
  # ---------------------------------------------------------------------------

  defp apply_search(properties, ""), do: properties

  defp apply_search(properties, search) do
    term = String.downcase(search)

    Enum.filter(properties, fn p ->
      String.contains?(String.downcase(p.title), term) or
        String.contains?(String.downcase(p.location), term)
    end)
  end

  defp apply_type_filter(properties, ""), do: properties

  defp apply_type_filter(properties, type) do
    Enum.filter(properties, &(to_string(&1.type) == type))
  end

  defp apply_status_filter(properties, ""), do: properties

  defp apply_status_filter(properties, status) do
    Enum.filter(properties, &(to_string(&1.status) == status))
  end
end
