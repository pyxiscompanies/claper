defmodule Claper.Moderation.ProfanityFilterTest do
  use ExUnit.Case, async: true

  alias Claper.Moderation.ProfanityFilter
  alias Claper.Posts.{Post, PostReply}
  alias Claper.Forms.FormSubmit
  alias Claper.WordClouds.Entry

  test "refuses text carrying bidirectional controls, which reorder what screens show" do
    for text <- [
          "\u202EkcuF",
          "\u2067tihs\u2069",
          "nice \u202Dsay\u202C",
          "\u202E\u202C",
          "\u202Ahello\u202C",
          "\u2066hi\u2069"
        ] do
      assert ProfanityFilter.profane?(text), inspect(text)
    end

    for display <- ["wall", "cloud"] do
      changeset =
        Entry.changeset(
          %Entry{},
          %{content: "\u202EkcuF", word_cloud_id: 1, attendee_identifier: "a"},
          display
        )

      refute changeset.valid?, display
    end

    for text <- [
          "Prayer",
          "help my friends",
          "\u05E9\u05DC\u05D5\u05DD",
          "\u0645\u0631\u062D\u0628\u0627"
        ] do
      refute ProfanityFilter.profane?(text), inspect(text)
    end
  end

  test "only collapses runs of at least three repeated letters" do
    for text <- ["fuuuuck", "shiiiit", "sh1tttt", "bitchhh", "assss"] do
      assert ProfanityFilter.profane?(text), text
    end

    for text <- [
          "rapping",
          "Rapping",
          "we were rapping",
          "I was rapping at the dance",
          "annal",
          "class",
          "button",
          "pass",
          "glass",
          "coffee",
          "balloon",
          "bookkeeper"
        ] do
      refute ProfanityFilter.profane?(text), text
    end
  end

  test "allows phrases with different separators without hiding other profanity" do
    for text <- ["hard core", "hard-core", "hard-core game", "hard...core"] do
      refute ProfanityFilter.profane?(text), text
    end

    assert ProfanityFilter.profane?("hard-core game ass")
  end

  test "recognizes masked words without blocking ordinary punctuation" do
    for text <- [
          "f**k",
          "f**ck",
          "s**t",
          "f***",
          "sh**",
          "f.ck",
          "sh.t",
          "f_ck",
          "f-ck",
          "b*tch",
          "b**ch"
        ] do
      assert ProfanityFilter.profane?(text), text
    end

    for text <- [
          "e.g.",
          "U.S.A",
          "re-enter",
          "t-shirt",
          "e-mail",
          "x-ray",
          "self-care",
          "ice_cream",
          "snake_case",
          "Q&A",
          "rock-n-roll",
          "co-op",
          "I.D.",
          "well-being",
          "know-how",
          "3 * 4",
          "#1",
          "Mr. T",
          "Matthew 26:52-54",
          "1 Nephi 3:7",
          "shell.",
          "she'll",
          "class-act",
          "pass-fail",
          "grass-fed"
        ] do
      refute ProfanityFilter.profane?(text), text
    end
  end

  test "normalizes and matches whole words and phrases" do
    for text <- ["ASS", "Cabrón", "cabr0n", "a$$", "assss", "hijo...de--puta"] do
      assert ProfanityFilter.profane?(text), text
    end

    for text <- ["Scunthorpe", "class", "assume", "grape", "Dickens"] do
      refute ProfanityFilter.profane?(text), text
    end
  end

  test "detects stretched, separated and symbol-substituted words on boundaries" do
    for text <- [
          "this is sh1tttt",
          "shiiiit",
          "fuuuuck",
          "s h i t",
          "s.h.i.t",
          "f-u-c-k",
          "f u c k you",
          "f*ck",
          "sh*t",
          "b!tch"
        ] do
      assert ProfanityFilter.profane?(text), text
    end

    for text <- [
          "class",
          "Scunthorpe",
          "assume",
          "Dickens",
          "grape",
          "a b c",
          "I am a k i d",
          "as",
          "pass",
          "glass",
          "bass guitar",
          "s h e",
          "3 * 4",
          "#1",
          "Mr. T"
        ] do
      refute ProfanityFilter.profane?(text), text
    end
  end

  test "handles invisible characters, symbols and separator boundaries" do
    for invisible <- [
          "\u200B",
          "\u200C",
          "\u200D",
          "\u200E",
          "\u200F",
          "\u202A",
          "\u202B",
          "\u202C",
          "\u202D",
          "\u202E",
          "\u2060",
          "\u2066",
          "\u2067",
          "\u2068",
          "\u2069",
          "\uFEFF",
          "\u00AD"
        ] do
      assert ProfanityFilter.profane?("f#{invisible}uck")
    end

    for text <- ["hello 🖕", "🖕🖕", "ass1", "ass@church.org"] do
      assert ProfanityFilter.profane?(text), text
    end

    for text <- [
          "assassin",
          "cocktail",
          "shiitake",
          "Sussex",
          "therapist",
          "button",
          "Matthew 26:52-54"
        ] do
      refute ProfanityFilter.profane?(text), text
    end
  end

  test "allows ordinary words without hiding other profanity" do
    for text <- [
          "trio",
          "TRIO",
          "martillo",
          "asno",
          "We are a trio",
          "concha",
          "heroína",
          "infierno",
          "hardcore"
        ] do
      refute ProfanityFilter.profane?(text), text
    end

    for word <- File.stream!("priv/profanity/allow.txt"),
        word = String.trim(word),
        word != "" and not String.starts_with?(word, "#") do
      refute ProfanityFilter.profane?(word), word
      refute ProfanityFilter.profane?(String.upcase(word)), word
    end

    assert ProfanityFilter.profane?("trio ass")

    # Deliberately NOT allowed for a youth audience (removed from Codex's first allow list).
    for text <- ["skeet", "twinkie", "pis", "xx", "maciza", "escort"] do
      assert ProfanityFilter.profane?(text), text
    end
  end

  test "form responses handle nil and recursively check nested values" do
    attrs = %{response: nil, form_id: 1, attendee_identifier: "a"}
    changeset = FormSubmit.changeset(%FormSubmit{response: %{old: "answer"}}, attrs)
    refute changeset.valid?
    assert changeset.errors[:response]

    for response <- [%{answer: ["hello", %{nested: "ass"}]}, %{answer: %{nested: ["ass"]}}] do
      changeset = FormSubmit.changeset(%FormSubmit{}, %{attrs | response: response})
      assert {"Let's keep it clean. Please try different words.", _} = changeset.errors[:response]
    end
  end

  test "attendee posts, nicknames, replies, cloud entries and form responses reject profanity" do
    for {field, changeset} <- [
          body: Post.attendee_changeset(%Post{}, %{body: "ass"}),
          name: Post.nickname_changeset(%Post{}, %{name: "ass"}),
          body:
            PostReply.changeset(%PostReply{}, %{
              body: "ass",
              author_role: :attendee,
              post_id: 1,
              attendee_identifier: "a"
            }),
          content:
            Entry.changeset(%Entry{}, %{
              content: "ass",
              word_cloud_id: 1,
              attendee_identifier: "a"
            }),
          response:
            FormSubmit.changeset(%FormSubmit{}, %{
              response: %{answer: "ass"},
              form_id: 1,
              attendee_identifier: "a"
            })
        ] do
      assert {"Let's keep it clean. Please try different words.", _} = changeset.errors[field]
    end

    assert Post.attendee_changeset(%Post{}, %{body: "hello"}).valid?
    assert Post.nickname_changeset(%Post{}, %{name: "David"}).valid?

    assert PostReply.changeset(%PostReply{}, %{
             body: "hello",
             author_role: :attendee,
             post_id: 1,
             attendee_identifier: "a"
           }).valid?

    assert Entry.changeset(%Entry{}, %{
             content: "hello",
             word_cloud_id: 1,
             attendee_identifier: "a"
           }).valid?

    assert FormSubmit.changeset(%FormSubmit{}, %{
             response: %{answer: "hello"},
             form_id: 1,
             attendee_identifier: "a"
           }).valid?

    assert PostReply.changeset(%PostReply{}, %{
             body: "ass",
             author_role: :host,
             post_id: 1,
             user_id: 1
           }).valid?
  end

  test "sentence punctuation at the end of a word is not a mask" do
    for text <- [
          "such as.",
          "same as!",
          "as...",
          "Thanks Ana!",
          "Ana.",
          "an!!",
          "an...",
          "in a bit!!",
          "bit...",
          "I'm bi!!!",
          "I calculated pi.",
          "pi!",
          "my twin!!!",
          "twin...",
          "call a cab!!!",
          "cab...",
          "what--",
          "ok_"
        ] do
      refute ProfanityFilter.profane?(text), text
    end

    for text <- ["f***", "sh**", "f**k!", "s**t.", "f.ck!", "f-ck...", "b*tch!!"] do
      assert ProfanityFilter.profane?(text), text
    end
  end

  test "abbreviations and initials are not read as masked words" do
    for text <- [
          "P.S.",
          "p.s.!",
          "p.s...",
          "p.s. i forgot my locker",
          "A.S.",
          "A.S.!",
          "my initials are A.S.",
          "U.S.A.",
          "e.g.",
          "i.e.",
          "co-op",
          "t-shirt",
          "x-ray"
        ] do
      refute ProfanityFilter.profane?(text), text
    end

    for text <- ["f.ck", "sh.t", "f-ck", "f_ck", "f**k", "a$$", "s.h.i.t"] do
      assert ProfanityFilter.profane?(text), text
    end
  end
end
