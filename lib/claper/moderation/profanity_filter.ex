defmodule Claper.Moderation.ProfanityNormalizer do
  @moduledoc false

  def normalize(text, leet \\ true) do
    text
    |> String.replace(
      ~r/[\x{180E}\x{200B}-\x{200F}\x{202A}-\x{202E}\x{2060}-\x{2064}\x{2066}-\x{2069}\x{FEFF}\x{00AD}]/u,
      ""
    )
    |> String.downcase()
    |> :unicode.characters_to_nfkd_binary()
    |> String.replace(~r/\p{M}+/u, "")
    |> map_leet(leet)
  end

  defp map_leet(text, false), do: text

  defp map_leet(text, true) do
    String.replace(text, ~r/[013457@$]/, fn char ->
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

  @allow_path Path.expand("../../../priv/profanity/allow.txt", __DIR__)
  @external_resource @allow_path
  @allow_terms @allow_path
               |> File.read!()
               |> String.split("\n", trim: true)
               |> Enum.reject(&String.starts_with?(&1, "#"))
               |> Enum.map(&Claper.Moderation.ProfanityNormalizer.normalize/1)
               |> Enum.map(&Enum.join(String.split(&1, ~r/[^\p{L}\p{N}]+/u, trim: true), " "))
               |> MapSet.new()
  @terms @paths
         |> Enum.flat_map(&(File.read!(&1) |> String.split("\n", trim: true)))
         |> Enum.map(&Claper.Moderation.ProfanityNormalizer.normalize/1)
         |> Enum.reject(fn term ->
           MapSet.member?(
             @allow_terms,
             Enum.join(String.split(term, ~r/[^\p{L}\p{N}]+/u, trim: true), " ")
           )
         end)
  @raw_terms @paths
             |> Enum.flat_map(&(File.read!(&1) |> String.split("\n", trim: true)))
             |> Enum.reject(&Regex.match?(~r/[\p{L}\p{N}]/u, &1))
  @wildcard_terms Enum.filter(@terms, &Regex.match?(~r/\A[a-z]+\z/, &1))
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

  # Bidirectional embedding, override and isolate controls (U+202A-U+202E, U+2066-U+2069)
  # reorder what a screen draws, so "\u202EkcuF" is checked as "kcuf" but shown as a swear
  # word. Nobody needs them to type an answer: text carrying one is refused outright.
  @bidi_controls ~r/[\x{202A}-\x{202E}\x{2066}-\x{2069}]/u

  def profane?(text) when is_binary(text) do
    Regex.match?(@bidi_controls, text) || screened_profane?(text)
  end

  def profane?(_), do: false

  defp screened_profane?(text) do
    normalized = Claper.Moderation.ProfanityNormalizer.normalize(text)
    masked = Claper.Moderation.ProfanityNormalizer.normalize(text, false)
    separated = String.replace(masked, ~r/[^\p{L}]+/u, " ")

    Enum.any?(@raw_terms, &String.contains?(text, &1)) || wildcard_match?(masked) ||
      Enum.any?([normalized, join_spelled_words(normalized), separated], fn candidate ->
        Enum.any?(
          [candidate, collapse_runs(candidate, 1), collapse_runs(candidate, 2)],
          fn variant ->
            Regex.match?(@matcher, variant) || wildcard_match?(variant)
          end
        )
      end)
  end

  defp collapse_runs(text, count) do
    String.replace(text, ~r/([a-z])\1{2,}/u, fn run ->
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
    Regex.scan(
      ~r/(?<![\p{L}\p{N}])[a-z]+(?:[*._\-#!%@\$]{1,3}[a-z]+)*(?:[*._\-#!%@\$]{1,3})?(?![\p{L}\p{N}*._\-#!%@\$])/u,
      text
    )
    |> Enum.any?(fn [word] ->
      # Ordinary sentence punctuation at the END of a word is never a mask
      # ("such as.", "Thanks Ana!", "pi.", "in a bit!!"); only * # % @ $ can be.
      word = String.replace(word, ~r/[._\-!]+\z/, "")
      # A period, dash or underscore is everyday punctuation, so it only counts as a mask
      # when it appears once inside a word of at least three letters ("f.ck", "sh.t",
      # "f-ck"), never in abbreviation chains or initials ("P.S.", "A.S.", "U.S.A.").
      soft_marks = Regex.scan(~r/[._\-]+/, word) |> length()
      letters = word |> String.replace(~r/[^a-z]/, "") |> String.length()

      # "f***" is a common fully masked form with only one visible letter.
      if (soft_marks == 0 or (soft_marks == 1 and letters >= 3)) and
           Regex.match?(
             ~r/\Af[*._\-#!%@\$]{3}\z|[a-z]{2,}[*._\-#!%@\$]{1,3}\z|[a-z][*._\-#!%@\$]{1,3}[a-z]/,
             word
           ) do
        pattern =
          Regex.scan(~r/[a-z]+|[*._\-#!%@\$]+/, word)
          |> Enum.map_join(fn [part] ->
            if Regex.match?(~r/\A[a-z]+\z/, part),
              do: part,
              else: "[a-z]{1,#{String.length(part)}}"
          end)

        regex = Regex.compile!("\\A" <> pattern <> "\\z")
        Enum.any?(@wildcard_terms, &Regex.match?(regex, &1))
      else
        false
      end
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

  defp profane_response?(value) when is_binary(value), do: profane?(value)

  defp profane_response?(value) when is_map(value),
    do: Enum.any?(Map.values(value), &profane_response?/1)

  defp profane_response?(value) when is_list(value), do: Enum.any?(value, &profane_response?/1)
  defp profane_response?(_), do: false

  def validate_response(changeset) do
    validate_change(changeset, :response, fn _, response ->
      if profane_response?(response),
        do: [response: gettext("Let's keep it clean. Please try different words.")],
        else: []
    end)
  end
end
