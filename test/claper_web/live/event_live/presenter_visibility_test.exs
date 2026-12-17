defmodule ClaperWeb.EventLive.PresenterVisibilityTest do
  use ClaperWeb.ConnCase

  import Phoenix.LiveViewTest
  import Claper.{PollsFixtures, PresentationsFixtures, WordCloudsFixtures}

  alias Claper.{Presentations, WordClouds}

  setup [:register_and_log_in_user]

  setup %{user: user} do
    presentation_file = presentation_file_fixture(%{user: user, length: 2}, [:event])
    presentation_state_fixture(%{presentation_file: presentation_file, poll_visible: false})
    %{presentation_file: presentation_file, event: presentation_file.event}
  end

  test "TV follows responses and manual switches, independently of poll_visible", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    poll = poll_fixture(%{presentation_file_id: file.id, title: "Poll question"})
    {:ok, manager, _} = live(conn, ~p"/e/#{event.code}/manage")
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")

    assert has_element?(presenter, "#slider")
    assert has_element?(presenter, "#poll.opacity-0")
    assert has_element?(manager, "#tv-answers-toggle", "TV: Slide")
    shortcut = ~s(aside button[phx-value-key="answers_view"][phx-key="Z"])
    manager |> element(shortcut) |> render_keydown()
    assert presentation_state(file).answers_view == "answers"
    assert has_element?(presenter, "#poll.opacity-100")
    assert has_element?(manager, "#tv-answers-toggle", "TV: Answers")

    {:ok, _} =
      Presentations.update_presentation_state(presentation_state(file), %{
        answers_view: nil,
        poll_visible: true
      })

    assert has_element?(presenter, "#poll.opacity-0")
    [option | _] = poll.poll_opts
    {:ok, _} = Claper.Polls.vote("attendee", event.uuid, [option], poll.id)
    assert has_element?(presenter, "#poll.opacity-100")
    assert has_element?(manager, "#tv-answers-toggle", "TV: Answers")
    manager |> element("#tv-answers-toggle") |> render_click()
    assert presentation_state(file).answers_view == "slide"
    assert has_element?(presenter, "#poll.opacity-0")
    assert has_element?(manager, "#tv-answers-toggle", "TV: Slide")
    manager |> element("#tv-answers-toggle") |> render_click()
    assert presentation_state(file).answers_view == "answers"
    assert has_element?(presenter, "#poll.opacity-100")

    {:ok, _} = Presentations.update_presentation_state(presentation_state(file), %{position: 1})
    assert presentation_state(file).answers_view == nil
    refute has_element?(manager, "#tv-answers-toggle")
  end

  test "layout controls update the TV and persist across slides", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    poll_fixture(%{presentation_file_id: file.id})
    {:ok, manager, _} = live(conn, ~p"/e/#{event.code}/manage")
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")

    manager |> element("#tv-answers-toggle") |> render_click()
    assert has_element?(presenter, "#poll.opacity-100")
    assert has_element?(manager, "#tv-layout-toggle", "Side panel")
    assert has_element?(presenter, ~s(#poll[class*="w-[38%]"][class*="backdrop-blur"]))
    shortcut = ~s(aside button[phx-value-key="answers_layout"][phx-key="L"])
    assert has_element?(manager, shortcut)
    manager |> element(shortcut) |> render_keydown()
    assert presentation_state(file).answers_layout == "full"
    assert has_element?(manager, "#tv-layout-toggle", "Full screen")
    assert has_element?(presenter, ~s(#poll[class*="w-full"][class*="bg-[#021A0A]"]))
    assert has_element?(presenter, "#poll .text-5xl")
    manager |> element("#tv-layout-toggle") |> render_click()
    assert presentation_state(file).answers_layout == "panel"
    assert has_element?(manager, "#tv-layout-toggle", "Side panel")
    manager |> element("#tv-layout-toggle") |> render_click()
    {:ok, _} = Presentations.update_presentation_state(presentation_state(file), %{position: 1})
    assert presentation_state(file).answers_layout == "full"
    refute has_element?(manager, "#tv-layout-toggle")
  end

  test "answer wall switches layouts without changing its cards", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    wall = word_cloud_fixture(%{presentation_file: file, display: "wall"})
    {:ok, entry} = WordClouds.submit_entry(event.uuid, wall, "a", "First idea")
    {:ok, manager, _} = live(conn, ~p"/e/#{event.code}/manage")
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")
    assert has_element?(presenter, ~s(#word-cloud[class*="w-[38%]"][class*="backdrop-blur"]))

    assert has_element?(
             presenter,
             ~s(#answer-wall[phx-hook="AnswerWall"][data-wall-id="#{wall.id}"] [data-wall-grid][class*="grid-cols-1"])
           )

    manager |> element("#tv-layout-toggle") |> render_click()
    assert has_element?(presenter, ~s(#word-cloud[class*="w-full"][class*="bg-[#021A0A]"]))

    assert has_element?(
             presenter,
             ~s(#answer-wall [data-wall-grid][class*="sm:grid-cols-3"][class*="xl:grid-cols-4"])
           )

    assert has_element?(presenter, ~s(#answer-#{entry.id}[style*="2.6rem"]), "First idea")
  end

  test "a vote landing after the slide changed does not put the old poll on the TV", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    poll = poll_fixture(%{presentation_file_id: file.id, title: "Old slide poll", position: 0})
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")
    assert has_element?(presenter, "#poll")

    {:ok, _} = Presentations.update_presentation_state(presentation_state(file), %{position: 1})
    refute has_element?(presenter, "#poll")

    [option | _] = poll.poll_opts
    {:ok, _} = Claper.Polls.vote("late-attendee", event.uuid, [option], poll.id)
    refute has_element?(presenter, "#poll")
  end

  test "visible wall entries reveal answers and hidden entries do not", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    wall = word_cloud_fixture(%{presentation_file: file, display: "wall"})
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")
    {:ok, manager, _} = live(conn, ~p"/e/#{event.code}/manage")
    assert has_element?(presenter, "#word-cloud.opacity-0")
    {:ok, _} = WordClouds.submit_entry(event.uuid, wall, "a", "First idea")
    assert has_element?(presenter, "#word-cloud.opacity-100")
    assert has_element?(manager, "#tv-answers-toggle", "TV: Answers")
    {:ok, _} = WordClouds.hide_word(event.uuid, wall, "first idea")
    assert has_element?(presenter, "#word-cloud.opacity-0")
  end

  test "answer wall projects answers in arrival order and removes hidden answers live", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    wall = word_cloud_fixture(%{presentation_file: file, title: "Share an idea", display: "wall"})
    {:ok, _} = WordClouds.submit_entry(event.uuid, wall, "a", "First idea")
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")
    assert has_element?(presenter, "#answer-wall .answer-card", "First idea")
    {:ok, _} = WordClouds.submit_entry(event.uuid, wall, "b", "Second idea")
    # Oldest first on the TV, so the cards already on screen keep their places.
    assert has_element?(presenter, "#answer-wall .answer-card:first-child", "First idea")
    assert has_element?(presenter, "#answer-wall .answer-card:last-child", "Second idea")
    {:ok, _} = WordClouds.hide_word(event.uuid, wall, "second idea")
    refute has_element?(presenter, "#answer-wall .answer-card", "Second idea")
  end

  test "grouped wall labels each answer with its author's group", %{
    conn: conn,
    presentation_file: file,
    event: event
  } do
    groups = for n <- 1..4, do: %{"reference" => "Reference #{n}", "text" => "Verse #{n}"}
    wall = word_cloud_fixture(%{presentation_file: file, display: "wall", groups: groups})
    WordClouds.assign_group(wall, "a")
    WordClouds.assign_group(wall, "b")
    {:ok, first} = WordClouds.submit_entry(event.uuid, wall, "a", "First idea")
    {:ok, second} = WordClouds.submit_entry(event.uuid, wall, "b", "Second idea")
    {:ok, missing} = WordClouds.submit_entry(event.uuid, wall, "c", "Unassigned idea")
    {:ok, presenter, _} = live(conn, ~p"/e/#{event.code}/presenter")
    refute has_element?(presenter, "#answer-#{missing.id} [data-group-number]")

    for entry <- [first, second] do
      group = WordClouds.entry_group(wall, entry)

      assert has_element?(
               presenter,
               "#answer-#{entry.id} [data-group-number='#{group.number}']",
               group.label
             )

      assert has_element?(presenter, "#answer-#{entry.id}", group.reference)
      assert has_element?(presenter, "#answer-#{entry.id}", entry.content)
    end

    assigned = WordClouds.assign_group(wall, "c")
    send(presenter.pid, {:word_cloud_entry_added, wall})

    assert has_element?(
             presenter,
             "#answer-#{missing.id} [data-group-number='#{assigned.number}']"
           )
  end

  defp presentation_state(presentation_file) do
    Presentations.get_presentation_file!(presentation_file.id, [:presentation_state]).presentation_state
  end
end
