defmodule Claper.Repo.Migrations.AddAnswersViewToPresentationStates do
  use Ecto.Migration

  def change do
    alter table(:presentation_states) do
      add :answers_view, :string
    end
  end
end
