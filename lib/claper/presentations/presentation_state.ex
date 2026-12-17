defmodule Claper.Presentations.PresentationState do
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer(),
          position: integer() | nil,
          chat_visible: boolean() | nil,
          poll_visible: boolean() | nil,
          answers_view: String.t() | nil,
          answers_layout: String.t(),
          join_screen_visible: boolean() | nil,
          chat_enabled: boolean() | nil,
          anonymous_chat_enabled: boolean() | nil,
          message_reaction_enabled: boolean() | nil,
          banned: [String.t()] | nil,
          show_only_pinned: boolean() | nil,
          show_attendee_count: boolean() | nil,
          slides_on_phones: boolean(),
          presentation_file_id: integer() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  schema "presentation_states" do
    field :position, :integer
    field :chat_visible, :boolean
    field :poll_visible, :boolean
    field :answers_view, :string
    field :answers_layout, :string, default: "panel"
    field :join_screen_visible, :boolean
    field :chat_enabled, :boolean
    field :anonymous_chat_enabled, :boolean
    field :message_reaction_enabled, :boolean, default: true
    field :banned, {:array, :string}, default: []
    field :show_only_pinned, :boolean, default: false
    field :show_attendee_count, :boolean, default: true
    field :slides_on_phones, :boolean, default: false

    belongs_to :presentation_file, Claper.Presentations.PresentationFile

    timestamps()
  end

  @doc false
  def changeset(presentation_state, attrs) do
    presentation_state
    |> cast(attrs, [
      :position,
      :chat_visible,
      :poll_visible,
      :answers_view,
      :answers_layout,
      :join_screen_visible,
      :banned,
      :presentation_file_id,
      :chat_enabled,
      :anonymous_chat_enabled,
      :show_only_pinned,
      :show_attendee_count,
      :slides_on_phones,
      :message_reaction_enabled
    ])
    |> validate_inclusion(:answers_view, ["slide", "answers"])
    |> validate_inclusion(:answers_layout, ["panel", "full"])
    |> reset_answers_on_position_change()
    |> validate_required([:answers_layout])
  end

  defp reset_answers_on_position_change(changeset) do
    if get_change(changeset, :position) != nil,
      do: put_change(changeset, :answers_view, nil),
      else: changeset
  end
end
