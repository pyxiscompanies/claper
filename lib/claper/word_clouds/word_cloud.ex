defmodule Claper.WordClouds.WordCloud do
  use Ecto.Schema
  import Ecto.Changeset
  use Gettext, backend: ClaperWeb.Gettext

  @type t :: %__MODULE__{
          id: integer(),
          title: String.t(),
          display: String.t(),
          position: integer() | nil,
          enabled: boolean(),
          show_results: boolean(),
          max_entries: integer(),
          hidden_words: [String.t()],
          groups: [map()],
          presentation_file_id: integer() | nil,
          entries: [Claper.WordClouds.Entry.t()] | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, only: [:title, :position]}
  schema "word_clouds" do
    field :title, :string
    field :display, :string, default: "cloud"
    field :position, :integer, default: 0
    field :enabled, :boolean, default: false
    field :show_results, :boolean, default: true
    field :max_entries, :integer, default: 1
    # Match keys the presenter took out of the cloud. The entries stay stored.
    field :hidden_words, {:array, :string}, default: []
    field :groups, {:array, :map}, default: []

    belongs_to :presentation_file, Claper.Presentations.PresentationFile
    has_many :entries, Claper.WordClouds.Entry

    timestamps()
  end

  @doc false
  def changeset(word_cloud, attrs \\ %{}) do
    word_cloud
    |> cast(attrs, [
      :title,
      :display,
      :position,
      :enabled,
      :show_results,
      :max_entries,
      :groups,
      :presentation_file_id
    ])
    |> validate_required([
      :title,
      :display,
      :presentation_file_id,
      :position,
      :max_entries
    ])
    |> validate_inclusion(:display, ["cloud", "wall"])
    |> validate_length(:title, max: 255, count: :codepoints)
    |> validate_number(:max_entries, greater_than_or_equal_to: 1, less_than_or_equal_to: 5)
    |> validate_change(:groups, &validate_groups/2)
    |> validate_groups_present()
  end

  defp validate_groups_present(changeset) do
    if is_nil(get_field(changeset, :groups)),
      do: add_error(changeset, :groups, gettext("can't be blank")),
      else: changeset
  end

  defp validate_groups(:groups, groups) do
    if length(groups) <= 12 and Enum.all?(groups, &valid_group?/1) do
      []
    else
      [groups: gettext("must contain at most 12 valid groups")]
    end
  end

  defp valid_group?(group) do
    Enum.all?(Map.keys(group), &(&1 in ["reference", "text", "label"])) and
      valid_group_text?(group["reference"], 60) and
      valid_group_text?(group["text"], 1200) and
      (not Map.has_key?(group, "label") or valid_group_text?(group["label"], 40))
  end

  defp valid_group_text?(value, max) when is_binary(value) do
    String.valid?(value) and String.trim(value) != "" and String.length(value) <= max
  end

  defp valid_group_text?(_, _), do: false
end
