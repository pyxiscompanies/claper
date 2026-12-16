defmodule Claper.Repo.Migrations.AddGroupsToWordClouds do
  use Ecto.Migration

  def change do
    alter table(:word_clouds) do
      add :groups, :map, null: false, default: fragment("'[]'::jsonb")
    end
  end
end
