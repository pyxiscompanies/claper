defmodule Claper.Repo.Migrations.AddSlidesOnPhonesToPresentationStates do
  use Ecto.Migration

  def change do
    alter table(:presentation_states) do
      add :slides_on_phones, :boolean, null: false, default: false
    end
  end
end
