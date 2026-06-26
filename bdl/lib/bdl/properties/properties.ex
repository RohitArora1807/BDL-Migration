defmodule Bdl.Properties do
  use Ash.Domain

  resources do
    resource Bdl.Properties.Property
    resource Bdl.Properties.PropertyMessage
    resource Bdl.Properties.PropertyInquiry
    resource Bdl.Properties.Favourite
    resource Bdl.Properties.HomepageContent
    resource Bdl.Properties.PropertyDraft
  end
end
