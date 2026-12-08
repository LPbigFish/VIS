defmodule CubeMeetWeb.CoreComponents do
  @moduledoc """
  Shared ui_stitch-style components for the public portal and organizer
  console: status badges, flash, honest empty/blocked states and the
  explicit demo-actor switcher. Presentation labels come from
  `CubeMeetWeb.Presentation`; components own no business rules.
  """

  use Phoenix.Component

  alias CubeMeetWeb.Presentation

  attr :status, :atom, required: true
  attr :label, :string, default: nil

  def status_badge(assigns) do
    ~H"""
    <span class={Presentation.badge_class(@status)}>
      {if @label, do: @label, else: Presentation.status_label(@status)}
    </span>
    """
  end

  attr :form, :map, required: true
  attr :field, :atom, required: true

  def field_error(assigns) do
    messages =
      assigns.form.source.errors
      |> Keyword.get_values(assigns.field)
      |> Enum.map(fn {message, opts} ->
        message
        |> Presentation.translate_error()
        |> interpolate(opts)
      end)

    assigns = assign(assigns, :messages, messages)

    ~H"""
    <%= for message <- @messages do %>
      <p class="field-error">{message}</p>
    <% end %>
    """
  end

  defp interpolate(text, opts) do
    Regex.replace(~r/%\{(\w+)\}/, text, fn _match, key ->
      case Keyword.fetch(opts, String.to_existing_atom(key)) do
        {:ok, value} -> to_string(value)
        :error -> ""
      end
    end)
  end

  attr :flash, :map, default: %{}, doc: "LiveView flash"

  def flash_group(assigns) do
    ~H"""
    <div id="flash-group" class="flash-group">
      <%= for {kind, message} <- @flash, message not in [nil, ""] do %>
        <div class={"flash flash-#{kind}"} role="alert">{message}</div>
      <% end %>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :body, :string, default: nil

  def empty_state(assigns) do
    ~H"""
    <div class="empty-state">
      <p class="empty-state-title">{@title}</p>
      <%= if @body do %><p class="empty-state-body">{@body}</p><% end %>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :body, :string, required: true
  slot :action

  def blocked_panel(assigns) do
    ~H"""
    <div class="blocked-panel card" role="alert">
      <p class="blocked-title">{@title}</p>
      <p class="blocked-body">{@body}</p>
      {render_slot(@action)}
    </div>
    """
  end

  attr :href, :string, required: true
  attr :current, :boolean, default: false
  slot :inner_block, required: true

  def console_link(assigns) do
    ~H"""
    <a class={if @current, do: "console-link console-link-active", else: "console-link"} href={@href}>
      {render_slot(@inner_block)}
    </a>
    """
  end

  attr :actor_id, :string, required: true
  attr :actor_notice, :string, default: nil
  attr :current_actor, :map, default: nil
  attr :users, :list, required: true
  attr :organizer_context, :boolean, default: false

  def actor_switcher(assigns) do
    ~H"""
    <div class="actor-switcher">
      <p class="actor-demo-notice">
        Demo ukázka bez přihlašování — rozhoduje uložený herec, pravidla oprávnění se vynucují nad daty.
      </p>
      <.form for={%{}} phx-change="set-actor" id="actor-switcher-form" class="actor-switcher-form">
        <label class="actor-switcher-label" for="actor-select">
          {if @current_actor, do: @current_actor.name, else: "Návštěvník"}
        </label>
        <select id="actor-select" name="actor_id" class="actor-select">
          <option value="visitor" selected={@actor_id == "visitor"}>Návštěvník (veřejnost)</option>
          <%= for user <- @users do %>
            <option value={Integer.to_string(user.id)} selected={@actor_id == Integer.to_string(user.id)}>
              {user.name}{if user.can_organize, do: " — organizátor"}
            </option>
          <% end %>
        </select>
        <%= if @actor_notice do %><p class="actor-notice">{@actor_notice}</p><% end %>
      </.form>
    </div>
    """
  end
end
