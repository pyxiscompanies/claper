defmodule Claper.Moderation.ProfanityFilterTest do
  use ExUnit.Case, async: true

  alias Claper.Moderation.ProfanityFilter
  alias Claper.Posts.{Post, PostReply}
  alias Claper.Forms.FormSubmit
  alias Claper.WordClouds.Entry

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
end
