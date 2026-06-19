defmodule BdlWeb.Buyer.ProfileLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.BuyerProfile

  @property_types [
    {"residential", "Residential"},
    {"commercial", "Commercial"},
    {"industrial", "Industrial"},
    {"land", "Land"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    profile =
      BuyerProfile
      |> Ash.Query.for_read(:get_by_user, %{user_id: user.id})
      |> Ash.read_one(authorize?: false)
      |> case do
        {:ok, p} -> p
        _ -> nil
      end

    {:ok,
     assign(socket,
       page_title: "My Profile",
       profile: profile,
       form: profile_to_form(profile),
       preferred_types: if(profile, do: profile.preferred_types || [], else: []),
       property_types: @property_types,
       saved: false,
       saving: false,
       errors: %{}
     )}
  end

  @impl true
  def handle_event("change_profile", %{"profile" => params}, socket) do
    {:noreply, assign(socket, form: params, saved: false)}
  end

  @impl true
  def handle_event("toggle_type", %{"type" => type}, socket) do
    types = socket.assigns.preferred_types

    updated =
      if type in types,
        do: List.delete(types, type),
        else: [type | types]

    {:noreply, assign(socket, preferred_types: updated, saved: false)}
  end

  @impl true
  def handle_event("save_profile", %{"profile" => params}, socket) do
    user = socket.assigns.current_user

    attrs = %{
      bio: nilify(params["bio"]),
      location: nilify(params["location"]),
      budget_min: parse_int(params["budget_min"]),
      budget_max: parse_int(params["budget_max"]),
      preferred_types: socket.assigns.preferred_types,
      website: nilify(params["website"])
    }

    result =
      case socket.assigns.profile do
        nil ->
          BuyerProfile
          |> Ash.Changeset.for_create(:create, Map.put(attrs, :user_id, user.id))
          |> Ash.create(authorize?: false)

        profile ->
          profile
          |> Ash.Changeset.for_update(:update, attrs)
          |> Ash.update(authorize?: false)
      end

    case result do
      {:ok, saved_profile} ->
        {:noreply,
         assign(socket,
           profile: saved_profile,
           form: profile_to_form(saved_profile),
           preferred_types: saved_profile.preferred_types || [],
           saved: true,
           errors: %{}
         )}

      {:error, %Ash.Error.Invalid{errors: errs}} ->
        errors =
          Enum.reduce(errs, %{}, fn e, acc ->
            field = to_string(Map.get(e, :field, "base"))
            msg = Map.get(e, :message, "is invalid")
            Map.put_new(acc, field, msg)
          end)

        {:noreply, assign(socket, errors: errors, saved: false)}

      {:error, _} ->
        {:noreply, assign(socket, errors: %{"base" => "Something went wrong. Please try again."}, saved: false)}
    end
  end

  # ── Template ──────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header bar (matches onboarding style) --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-3xl mx-auto px-4 py-5 flex items-center gap-5">
          <%!-- Avatar initials --%>
          <div class="w-14 h-14 rounded-full bg-[#FFD20A] flex items-center justify-center font-bold text-[#181F27] text-xl shrink-0 select-none">
            {String.first(@current_user.first_name) |> String.upcase()}{String.first(@current_user.last_name) |> String.upcase()}
          </div>
          <div class="flex-1 min-w-0">
            <h1 class="text-xl font-bold text-white leading-tight">
              {@current_user.first_name} {@current_user.last_name}
            </h1>
            <p class="text-sm text-gray-400 truncate">{@current_user.email}</p>
          </div>
          <.link navigate="/dashboard" class="shrink-0 text-sm text-gray-400 hover:text-white transition-colors flex items-center gap-1">
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
            </svg>
            Dashboard
          </.link>
        </div>
      </div>

      <%!-- Page body --%>
      <div class="max-w-3xl mx-auto px-4 py-8">

        <%!-- Success banner --%>
        <div
          :if={@saved}
          class="mb-6 flex items-center gap-3 bg-green-50 border border-green-200 text-green-800 rounded-xl px-4 py-3 text-sm"
        >
          <svg class="w-4 h-4 shrink-0 text-green-600" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
          </svg>
          Profile saved successfully!
        </div>

        <%!-- Base error --%>
        <div
          :if={@errors["base"]}
          class="mb-6 bg-red-50 border border-red-200 text-red-700 rounded-xl px-4 py-3 text-sm"
        >
          {@errors["base"]}
        </div>

        <%!-- Form card --%>
        <form phx-submit="save_profile" phx-change="change_profile" class="bg-white rounded-2xl shadow-sm border border-gray-100 divide-y divide-gray-100">

          <%!-- Section: About --%>
          <div class="px-6 py-6">
            <h2 class="text-base font-semibold text-gray-900 mb-4">About You</h2>
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">
                Bio
              </label>
              <textarea
                name="profile[bio]"
                rows="4"
                placeholder="Tell sellers a little about yourself — your experience, goals, or what you're looking for..."
                class="w-full px-4 py-3 border border-gray-200 rounded-xl bg-gray-50 text-sm resize-none focus:outline-none focus:border-gray-400 focus:ring-2 focus:ring-gray-200 transition-colors"
              >{@form["bio"]}</textarea>
            </div>
          </div>

          <%!-- Section: Location --%>
          <div class="px-6 py-6">
            <h2 class="text-base font-semibold text-gray-900 mb-4">Location</h2>
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">
                City / Region
              </label>
              <div class="relative">
                <svg class="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
                </svg>
                <input
                  type="text"
                  name="profile[location]"
                  value={@form["location"]}
                  placeholder="e.g. Austin, TX"
                  class={[input_class(@errors["location"]), "pl-10"]}
                />
              </div>
              <.field_error error={@errors["location"]} />
            </div>
          </div>

          <%!-- Section: Budget --%>
          <div class="px-6 py-6">
            <h2 class="text-base font-semibold text-gray-900 mb-1">Budget Range</h2>
            <p class="text-sm text-gray-500 mb-4">Set your typical property investment range</p>
            <div class="grid grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-2">Minimum ($)</label>
                <div class="relative">
                  <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-gray-400 text-sm font-medium">$</span>
                  <input
                    type="number"
                    name="profile[budget_min]"
                    value={@form["budget_min"]}
                    placeholder="100,000"
                    min="0"
                    class={[input_class(@errors["budget_min"]), "pl-7"]}
                  />
                </div>
                <.field_error error={@errors["budget_min"]} />
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-2">Maximum ($)</label>
                <div class="relative">
                  <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-gray-400 text-sm font-medium">$</span>
                  <input
                    type="number"
                    name="profile[budget_max]"
                    value={@form["budget_max"]}
                    placeholder="500,000"
                    min="0"
                    class={[input_class(@errors["budget_max"]), "pl-7"]}
                  />
                </div>
                <.field_error error={@errors["budget_max"]} />
              </div>
            </div>
          </div>

          <%!-- Section: Property Types --%>
          <div class="px-6 py-6">
            <h2 class="text-base font-semibold text-gray-900 mb-1">Preferred Property Types</h2>
            <p class="text-sm text-gray-500 mb-4">Select all that apply</p>
            <div class="flex flex-wrap gap-2">
              <button
                :for={{value, label} <- @property_types}
                type="button"
                phx-click="toggle_type"
                phx-value-type={value}
                class={[
                  "px-5 py-2 rounded-full text-sm font-medium border-2 transition-all",
                  if(value in @preferred_types,
                    do: "bg-[#FFD20A] border-[#FFD20A] text-[#181F27] shadow-sm",
                    else: "bg-white border-gray-200 text-gray-600 hover:border-gray-300"
                  )
                ]}
              >
                {label}
              </button>
            </div>
          </div>

          <%!-- Section: Website --%>
          <div class="px-6 py-6">
            <h2 class="text-base font-semibold text-gray-900 mb-4">
              Website
              <span class="ml-1.5 text-xs font-normal text-gray-400">optional</span>
            </h2>
            <div class="relative">
              <svg class="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1" />
              </svg>
              <input
                type="url"
                name="profile[website]"
                value={@form["website"]}
                placeholder="https://yoursite.com"
                class={[input_class(@errors["website"]), "pl-10"]}
              />
            </div>
            <.field_error error={@errors["website"]} />
          </div>

          <%!-- Submit footer --%>
          <div class="px-6 py-5 bg-gray-50 rounded-b-2xl flex items-center justify-between gap-4">
            <p class="text-xs text-gray-400">Changes are saved to your buyer profile</p>
            <button
              type="submit"
              class="px-8 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm
                     hover:bg-[#E6BD09] active:scale-95 transition-all shadow-sm"
            >
              Save Profile
            </button>
          </div>

        </form>
      </div>
    </div>
    """
  end

  # ── Function components ────────────────────────────────────────────────────

  attr :error, :string, default: nil

  defp field_error(%{error: nil} = assigns), do: ~H""
  defp field_error(assigns) do
    ~H"""
    <p class="text-red-500 text-xs mt-1">{@error}</p>
    """
  end

  # ── Helpers ───────────────────────────────────────────────────────────────

  defp input_class(nil),
    do: "w-full px-4 py-3 border border-gray-200 rounded-xl bg-gray-50 text-sm focus:outline-none focus:border-gray-400 focus:ring-2 focus:ring-gray-200 transition-colors"

  defp input_class(_error),
    do: "w-full px-4 py-3 border border-red-400 rounded-xl bg-gray-50 text-sm focus:outline-none focus:ring-2 focus:ring-red-100"

  defp profile_to_form(nil) do
    %{"bio" => "", "location" => "", "budget_min" => "", "budget_max" => "", "website" => ""}
  end

  defp profile_to_form(p) do
    %{
      "bio" => p.bio || "",
      "location" => p.location || "",
      "budget_min" => if(p.budget_min, do: to_string(p.budget_min), else: ""),
      "budget_max" => if(p.budget_max, do: to_string(p.budget_max), else: ""),
      "website" => p.website || ""
    }
  end

  defp parse_int(""), do: nil
  defp parse_int(nil), do: nil
  defp parse_int(s) when is_binary(s) do
    case Integer.parse(s) do
      {n, _} -> n
      :error -> nil
    end
  end

  defp nilify(""), do: nil
  defp nilify(v), do: v
end
