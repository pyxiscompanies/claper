defmodule Claper.Moderation.ProfanityNormalizer do
  @moduledoc false

  def normalize(text) do
    text
    |> String.downcase()
    |> :unicode.characters_to_nfkd_binary()
    |> String.replace(~r/\p{M}+/u, "")
    |> String.replace(~r/[013457@$]/, fn char ->
      %{
        "0" => "o",
        "1" => "i",
        "3" => "e",
        "4" => "a",
        "5" => "s",
        "7" => "t",
        "@" => "a",
        "$" => "s"
      }[char]
    end)
    |> String.replace(~r/([a-z])\1{2,}/u, "\\1\\1")
  end
end

defmodule Claper.Moderation.ProfanityFilter do
  @moduledoc "Checks participant text against the bundled profanity lists."
  import Ecto.Changeset
  use Gettext, backend: ClaperWeb.Gettext

  @paths for file <- ~w(en.txt es.txt extra.txt),
             do: Path.expand("../../../priv/profanity/#{file}", __DIR__)
  for path <- @paths, do: @external_resource(path)

  @patterns @paths
            |> Enum.flat_map(&(File.read!(&1) |> String.split("\n", trim: true)))
            |> Enum.map(&Claper.Moderation.ProfanityNormalizer.normalize/1)
            |> Enum.map(fn term ->
              term
              |> String.split(~r/[^\p{L}\p{N}]+/u, trim: true)
              |> Enum.map_join("[^\\p{L}\\p{N}]+", &Regex.escape/1)
            end)
            |> Enum.reject(&(&1 == ""))
            |> Enum.uniq()
  @matcher Regex.compile!(
             "(?<![\\p{L}\\p{N}])(?:" <> Enum.join(@patterns, "|") <> ")(?![\\p{L}\\p{N}])",
             "u"
           )

  def profane?(text) when is_binary(text),
    do: Regex.match?(@matcher, Claper.Moderation.ProfanityNormalizer.normalize(text))

  def profane?(_), do: false

  def validate(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if profane?(value),
        do: [{field, gettext("Let's keep it clean. Please try different words.")}],
        else: []
    end)
  end

  def validate_response(changeset) do
    validate_change(changeset, :response, fn _, response ->
      if Enum.any?(Map.values(response), &profane?/1),
        do: [response: gettext("Let's keep it clean. Please try different words.")],
        else: []
    end)
  end
end
