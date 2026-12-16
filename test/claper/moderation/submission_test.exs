defmodule Claper.Moderation.SubmissionTest do
  use Claper.DataCase

  alias Claper.{Events.Event, Forms, Posts, WordClouds}

  import Claper.{
    EventsFixtures,
    FormsFixtures,
    PostsFixtures,
    PresentationsFixtures,
    WordCloudsFixtures
  }

  test "attendee posts reject profanity before saving or broadcasting" do
    event = event_fixture()
    presentation = presentation_file_fixture(%{event: event})

    presentation_state_fixture(%{
      presentation_file: presentation,
      chat_enabled: true,
      anonymous_chat_enabled: true
    })

    Event.subscribe(event.uuid)
    actor = {:attendee, "attendee", "Ada"}
    assert {:error, %Ecto.Changeset{}} = Posts.create_attendee_post(event, actor, %{body: "ass"})
    refute_received {:post_created, _}
    assert {:ok, _} = Posts.create_attendee_post(event, actor, %{body: "hello"})
    assert_received {:post_created, _}
  end

  test "attendee replies reject profanity before saving or broadcasting" do
    event = event_fixture()
    post = post_fixture(%{event: event, user_id: nil, attendee_identifier: "attendee"})
    Event.subscribe(event.uuid)
    actor = {:attendee, "attendee", "Ada"}
    assert {:error, %Ecto.Changeset{}} = Posts.create_post_reply(event, post.uuid, actor, "ass")
    assert Posts.get_post!(post.uuid, [:replies]).replies == []
    refute_received {:post_updated, _}
    assert {:ok, _} = Posts.create_post_reply(event, post.uuid, actor, "hello")
    assert_received {:post_updated, _}
  end

  test "word clouds reject profanity before saving or broadcasting" do
    presentation = presentation_file_fixture(%{}, [:event])
    cloud = word_cloud_fixture(%{presentation_file: presentation})
    Event.subscribe(presentation.event.uuid)

    assert {:error, %Ecto.Changeset{}} =
             WordClouds.submit_entry(presentation.event.uuid, cloud, "attendee", "ass")

    assert WordClouds.list_entries(cloud.id) == []
    refute_received {:word_cloud_entry_added, _}
    assert {:ok, _} = WordClouds.submit_entry(presentation.event.uuid, cloud, "attendee", "hello")
    assert_received {:word_cloud_entry_added, _}
  end

  test "form answers reject profanity before saving or broadcasting" do
    presentation = presentation_file_fixture(%{}, [:event])
    form = form_fixture(%{presentation_file_id: presentation.id})
    Event.subscribe(presentation.event.uuid)

    attrs = %{
      "form_id" => form.id,
      "attendee_identifier" => "attendee",
      "response" => %{"Name" => "ass"}
    }

    assert {:error, %Ecto.Changeset{}} =
             Forms.create_or_update_form_submit(presentation.event.uuid, attrs)

    assert Forms.get_form_submit("attendee", form.id) == nil
    refute_received {:form_submit_created, _}

    assert {:ok, _} =
             Forms.create_or_update_form_submit(
               presentation.event.uuid,
               put_in(attrs, ["response", "Name"], "hello")
             )

    assert_received {:form_submit_created, _}
  end
end
