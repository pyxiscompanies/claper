defmodule Claper.Repo.Migrations.AddAnswersLayoutToPresentationStates do
  use Ecto.Migration

  def change do
    alter table(:presentation_states) do
      add :answers_layout, :string, null: false, default: "panel"
    end
  end
end
