defmodule Claper.WordClouds.GroupMember do
  use Ecto.Schema

  schema "word_cloud_group_members" do
    field :attendee_identifier, :string
    field :group_number, :integer

    belongs_to :word_cloud, Claper.WordClouds.WordCloud
    belongs_to :user, Claper.Accounts.User

    timestamps()
  end
end
