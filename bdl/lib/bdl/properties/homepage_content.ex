defmodule Bdl.Properties.HomepageContent do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  # Day 6: hero text, featured property IDs, platform stats — CMS-style content

  postgres do
    table "homepage_content"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
