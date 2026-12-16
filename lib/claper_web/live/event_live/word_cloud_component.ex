defmodule ClaperWeb.EventLive.WordCloudComponent do
  use ClaperWeb, :live_component

  @impl true
  def render(assigns) do
    assigns =
      assigns
      |> assign_new(:rejected_answers, fn -> [] end)
      |> assign_new(:group, fn -> nil end)
      |> assign(
        :own_words,
        Enum.reject(assigns.entries, &(&1.normalized_content in assigns.word_cloud.hidden_words))
      )
      |> then(fn assigns ->
        assign(
          assigns,
          :remaining,
          max(assigns.word_cloud.max_entries - length(assigns.own_words), 0)
        )
      end)

    ~H"""
    <div class="font-display">
      <div id="extended-word-cloud" class="w-full rounded-2xl bg-gray-900 p-4 text-gray-100">
        <p class="word-cloud-eyebrow mb-1 text-xs font-semibold text-gray-400">
          {if @word_cloud.display == "wall",
            do: gettext("Answer wall"),
            else: gettext("Current word cloud")}
        </p>
        <div
          :if={@word_cloud.display == "wall" and @group}
          id="wall-group"
          data-group-number={@group.number}
          class="mb-3 rounded-xl border border-[#D5B56D] bg-[#0D3520] p-3 text-[#F8F4E9]"
        >
          <p class="mb-1 text-sm font-bold">{@group.label} · {@group.reference}</p>
          <p
            phx-no-format
            class="max-h-32 overflow-y-auto whitespace-pre-line font-serif text-base leading-snug"
          >{@group.text}</p>
        </div>
        <p class="word-cloud-title mb-1 text-lg font-bold leading-snug text-white">
          {@word_cloud.title}
        </p>
        <p
          :if={@remaining > 0 and @word_cloud.display == "cloud"}
          class="word-cloud-helper mb-4 text-sm text-gray-400"
        >
          {gettext("Type your own word or phrase")}
        </p>

        <form
          :if={@remaining > 0 and @word_cloud.display == "cloud"}
          id={"#{@id}-form-#{length(@entries)}"}
          phx-submit="submit-word"
          class="flex items-center gap-2"
        >
          <input
            type="text"
            name="word"
            maxlength="60"
            autocomplete="off"
            required
            placeholder={gettext("Type one word or a short phrase...")}
            class="input min-w-0 flex-1 border border-gray-600 bg-gray-800 text-sm text-white placeholder:text-gray-500"
          />
          <button
            type="submit"
            phx-disable-with="..."
            class="btn-gradient shrink-0 rounded-lg px-4 py-2 text-sm font-bold"
          >
            {gettext("Send")}
          </button>
        </form>

        <form
          :if={@remaining > 0 and @word_cloud.display == "wall"}
          id={"#{@id}-answer-form-#{length(@entries)}"}
          phx-submit="submit-word"
          phx-hook="AnswerCounter"
          class="mt-2 flex flex-col gap-2"
        >
          <p :if={@word_cloud.max_entries > 1} class="text-sm text-gray-300">
            {ngettext(
              "Fill in the box, then tap Send.",
              "Fill in the boxes, then tap Send.",
              @remaining
            )}
          </p>
          <div :for={index <- 0..(@remaining - 1)} data-answer-box>
            <% number = length(@own_words) + index + 1 %>
            <div class="flex items-center justify-between gap-2">
              <label for={"#{@id}-answer-#{number}"} class="text-sm font-semibold text-gray-200">
                {if @word_cloud.max_entries == 1,
                  do: gettext("Your answer"),
                  else: gettext("Answer %{index}", index: number)}
              </label>
              <span class="text-sm text-gray-300" aria-live="polite">
                <span data-answer-count>0</span> / 140
              </span>
            </div>
            <textarea
              id={"#{@id}-answer-#{number}"}
              name="words[]"
              maxlength="140"
              rows={if @word_cloud.max_entries == 1, do: "4", else: "3"}
              class="block w-full resize-y rounded-lg border border-gray-500 bg-gray-800 p-2 text-base text-white"
            >{Enum.at(@rejected_answers, index, "")}</textarea>
          </div>
          <button
            type="submit"
            phx-disable-with="..."
            class="btn-gradient self-end rounded-lg px-4 py-2 text-sm font-bold"
          >
            {gettext("Send")}
          </button>
        </form>

        <p
          :if={@word_cloud.display == "wall" and @entries != [] and @remaining > 0}
          class="mt-3 text-sm text-gray-300"
        >
          {ngettext(
            "You can send one more answer.",
            "You can send %{count} more answers.",
            @remaining
          )}
        </p>
        <p
          :if={@word_cloud.display == "wall" and @remaining == 0}
          data-submitted
          class="mt-3 text-sm text-gray-300"
        >
          {gettext("You have reached the answer limit.")}
        </p>
        <p
          :if={@word_cloud.display == "wall" and @own_words != []}
          class="mt-4 text-sm font-bold text-white"
        >
          {gettext("Your answers")}
        </p>

        <p
          :if={@word_cloud.display == "cloud" and @remaining > 0 and @entries != []}
          class="mt-2 text-xs text-gray-400"
        >
          {ngettext(
            "You can send one more word.",
            "You can send %{count} more words.",
            @remaining
          )}
        </p>

        <p
          :if={@word_cloud.display == "cloud" and @remaining == 0}
          data-submitted
          class="text-sm text-gray-400"
        >
          {gettext("Thanks! Your word has been added to the cloud.")}
        </p>

        <div :if={@own_words != []} class="mt-3 flex flex-wrap gap-1">
          <span
            :for={entry <- @own_words}
            class="rounded-full bg-gray-800 px-3 py-1 text-xs font-semibold text-gray-200"
          >
            {entry.content}
          </span>
        </div>

        <div
          :if={@word_cloud.display == "wall" and @word_cloud.show_results and @words != []}
          class="mt-4 space-y-2"
        >
          <p class="text-sm font-bold text-white">{gettext("Answers")}</p>
          <p
            :for={answer <- @words}
            class="rounded-lg bg-gray-800 p-3 text-sm text-gray-100 break-words"
          >
            {answer.content}
          </p>
        </div>

        <ClaperWeb.Component.WordCloud.cloud
          :if={@word_cloud.display == "cloud" and @word_cloud.show_results and @words != []}
          id={"#{@id}-cloud"}
          words={@words}
          text_color="#E2C07A"
          class="mt-4 py-2"
        />
      </div>
    </div>
    """
  end
end
