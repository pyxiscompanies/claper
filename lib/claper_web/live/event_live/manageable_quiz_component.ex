defmodule ClaperWeb.EventLive.ManageableQuizComponent do
  use ClaperWeb, :live_component

  @impl true
  def mount(socket) do
    {:ok,
     socket
     |> assign(current_question_idx: -1)
     |> assign_new(:current_question, fn -> nil end)
     |> assign_new(:average_score, fn -> 0 end)}
  end

  @impl true
  def update(assigns, socket) do
    socket = assign(socket, assigns)

    socket =
      if Map.has_key?(assigns, :quiz) do
        assign(socket, :average_score, Claper.Quizzes.calculate_average_score(assigns.quiz.id))
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      id={"#{@id}"}
      class={"#{if @answers_visible, do: "opacity-100", else: "opacity-0 pointer-events-none"} #{if @answers_layout == "full", do: "h-full w-full flex flex-col overflow-y-auto bg-[#021A0A] absolute z-30 left-0 top-0 p-10 transition-opacity", else: "h-full w-[38%] flex flex-col overflow-y-auto bg-[#021A0A]/90 backdrop-blur border-l border-[#D5B56D] absolute z-30 right-0 top-0 p-5 transition-opacity"}"}
    >
      <div class={
        if @answers_layout == "full",
          do: "w-full md:w-1/2 mx-auto h-full",
          else: "w-full mx-auto h-full"
      }>
        <p class={"#{if @answers_layout == "full", do: (if @iframe, do: "text-xl mb-12", else: "text-5xl mb-24"), else: (if @iframe, do: "text-base mb-4", else: "text-2xl mb-6")} text-white font-bold text-center line-clamp-2"}>
          <span :if={@current_question_idx < 0}>{@quiz.title}</span>
          <span :if={@current_question_idx >= 0}>
            {Enum.at(@quiz.quiz_questions, @current_question_idx).content}
          </span>
        </p>

        <div
          :if={@current_question_idx == -1}
          class={"#{if @iframe, do: "space-y-5", else: "space-y-8"} flex flex-col text-white text-center"}
        >
          <p class="font-semibold text-2xl">{gettext("Average score")}:</p>
          <p class="font-semibold text-5xl">
            {@average_score}/{length(@quiz.quiz_questions)}
          </p>
        </div>

        <div
          :if={@current_question_idx >= 0}
          class={"#{if @iframe, do: "space-y-5", else: "space-y-8"} flex flex-col text-white text-center"}
        >
          <%= for {opt, _idx} <- Enum.with_index(Enum.at(@quiz.quiz_questions, @current_question_idx).quiz_question_opts) do %>
            <div class={"bg-gray-500 px-5 py-5 rounded-xl flex justify-between items-center relative text-white #{if opt.is_correct, do: "bg-green-600"} #{if not opt.is_correct, do: ""}"}>
              <div class="bg-primary h-full absolute left-0 transition-all rounded-l-3xl"></div>
              <div class="flex space-x-3 justify-between w-full items-center z-10 text-left">
                <span class="flex-1 pr-2 text-xl">{opt.content}</span>
                <span class="text-xl">{opt.percentage}% ({opt.response_count})</span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end
end
