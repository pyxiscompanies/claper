defmodule Claper.Repo.Migrations.CreateWordCloudGroupMembers do
  use Ecto.Migration

  def change do
    create table(:word_cloud_group_members) do
      add :word_cloud_id, references(:word_clouds, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all)
      add :attendee_identifier, :string
      add :group_number, :integer, null: false

      timestamps()
    end

    create unique_index(:word_cloud_group_members, [:word_cloud_id, :user_id],
             where: "user_id IS NOT NULL"
           )

    create unique_index(:word_cloud_group_members, [:word_cloud_id, :attendee_identifier],
             where: "attendee_identifier IS NOT NULL"
           )
  end
end
