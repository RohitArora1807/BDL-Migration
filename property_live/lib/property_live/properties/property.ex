defmodule PropertyLive.Properties.Property do
  @moduledoc """
  Plain Elixir struct representing a property listing.

  No database — all data lives as module attributes in the Properties context.
  In Phase 3, this becomes an Ecto schema backed by a real table.
  The context API (list_properties/0, get_property!/1) stays identical,
  so LiveViews won't need to change when we add the DB.
  """

  @type status :: :available | :pending | :sold
  @type property_type :: :apartment | :house | :condo | :townhouse | :villa

  @type t :: %__MODULE__{
          id: String.t(),
          title: String.t(),
          price: pos_integer(),
          bedrooms: non_neg_integer(),
          bathrooms: non_neg_integer(),
          area_sqft: pos_integer(),
          location: String.t(),
          type: property_type(),
          status: status(),
          description: String.t()
        }

  defstruct [
    :id,
    :title,
    :price,
    :bedrooms,
    :bathrooms,
    :area_sqft,
    :location,
    :type,
    :status,
    :description
  ]
end
