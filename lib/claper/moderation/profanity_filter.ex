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
  end
end

defmodule Claper.Moderation.ProfanityFilter do
  @moduledoc "Checks participant text against the bundled profanity lists."
  import Ecto.Changeset
  use Gettext, backend: ClaperWeb.Gettext

  @paths for file <- ~w(en.txt es.txt extra.txt),
             do: Path.expand("../../../priv/profanity/#{file}", __DIR__)
  for path <- @paths, do: @external_resource(path)

  @terms @paths
         |> Enum.flat_map(&(File.read!(&1) |> String.split("\n", trim: true)))
         |> Enum.map(&Claper.Moderation.ProfanityNormalizer.normalize/1)
  @wildcard_terms @terms
                  |> Enum.filter(&Regex.match?(~r/\A[a-z]+\z/, &1))
                  |> Enum.flat_map(fn term ->
                    chars = String.graphemes(term)

                    for index <- 1..(length(chars) - 2)//1, length(chars) >= 3 do
                      chars |> List.replace_at(index, "*") |> Enum.join()
                    end
                  end)
                  |> MapSet.new()
  @patterns @terms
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

  def profane?(text) when is_binary(text) do
    normalized = Claper.Moderation.ProfanityNormalizer.normalize(text)

    Enum.any?([normalized, join_spelled_words(normalized)], fn candidate ->
      Enum.any?(
        [candidate, collapse_runs(candidate, 1), collapse_runs(candidate, 2)],
        fn variant ->
          Regex.match?(@matcher, variant) || wildcard_match?(variant)
        end
      )
    end)
  end

  def profane?(_), do: false

  defp collapse_runs(text, count) do
    String.replace(text, ~r/([a-z])\1+/u, fn run ->
      String.duplicate(String.first(run), min(String.length(run), count))
    end)
  end

  defp join_spelled_words(text) do
    String.replace(
      text,
      ~r/(?<![\p{L}\p{N}])[a-z](?:[^\p{L}\p{N}]+[a-z]){2,}(?![\p{L}\p{N}])/u,
      fn run ->
        String.replace(run, ~r/[^a-z]/, "")
      end
    )
  end

  defp wildcard_match?(text) do
    Regex.scan(~r/(?<![\p{L}\p{N}])[a-z]+[*!#%][a-z]+(?![\p{L}\p{N}])/u, text)
    |> Enum.any?(fn [word] ->
      MapSet.member?(@wildcard_terms, String.replace(word, ~r/[*!#%]/, "*"))
    end)
  end

  def validate(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if profane?(value),
        do: [
          {field,
           {gettext("Let's keep it clean. Please try different words."), [validation: :profanity]}}
        ],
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
