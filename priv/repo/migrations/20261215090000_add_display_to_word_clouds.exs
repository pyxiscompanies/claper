defmodule Claper.Repo.Migrations.AddDisplayToWordClouds do
  use Ecto.Migration

  def change do
    alter table(:word_clouds) do
      add :display, :string, null: false, default: "cloud"
    end
  end
end
