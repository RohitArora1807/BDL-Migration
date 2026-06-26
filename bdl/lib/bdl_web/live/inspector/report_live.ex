defmodule BdlWeb.Inspector.ReportLive do
  use BdlWeb, :live_view
  require Logger

  alias Bdl.Properties.Property

  @conditions ["Excellent", "Good", "Fair", "Poor"]

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case Ash.get(Property, id, authorize?: false) do
      {:ok, property} ->
        summary = property.inspection_summary || %{}

        {:ok,
         socket
         |> assign(
           page_title: "Inspection Report",
           property: property,
           condition:  Map.get(summary, "condition",  "Good"),
           score:      to_string(Map.get(summary, "score", "")),
           structural: Map.get(summary, "structural", ""),
           roof:       Map.get(summary, "roof",       ""),
           electrical: Map.get(summary, "electrical", ""),
           plumbing:   Map.get(summary, "plumbing",   ""),
           hvac:       Map.get(summary, "hvac",       ""),
           repairs:    Map.get(summary, "repairs",    ""),
           notes:      Map.get(summary, "notes",      ""),
           errors:     %{},
           flash_msg:  nil,
           flash_type: nil
         )
         |> allow_upload(:main_image,
           accept: ~w(image/jpeg image/png image/webp),
           max_entries: 1,
           max_file_size: 10_000_000,
           chunk_size: 512_000,
           auto_upload: true
         )
         |> allow_upload(:inspection_images,
           accept: ~w(image/jpeg image/png image/webp),
           max_entries: 20,
           max_file_size: 10_000_000,
           chunk_size: 512_000,
           auto_upload: true
         )}

      {:error, _} ->
        {:ok, redirect(socket, to: "/inspector")}
    end
  end

  @impl true
  def handle_event("validate", params, socket) do
    {:noreply,
     assign(socket,
       condition:  Map.get(params, "condition",  socket.assigns.condition),
       score:      Map.get(params, "score",      socket.assigns.score),
       structural: Map.get(params, "structural", socket.assigns.structural),
       roof:       Map.get(params, "roof",       socket.assigns.roof),
       electrical: Map.get(params, "electrical", socket.assigns.electrical),
       plumbing:   Map.get(params, "plumbing",   socket.assigns.plumbing),
       hvac:       Map.get(params, "hvac",       socket.assigns.hvac),
       repairs:    Map.get(params, "repairs",    socket.assigns.repairs),
       notes:      Map.get(params, "notes",      socket.assigns.notes)
     )}
  end

  @impl true
  def handle_event("cancel_upload", %{"ref" => ref, "upload" => upload}, socket) do
    {:noreply, cancel_upload(socket, String.to_existing_atom(upload), ref)}
  end

  @impl true
  def handle_event("submit_report", params, socket) do
    score = parse_int(params["score"])

    errors =
      %{}
      |> maybe_err(:score, is_nil(score) or score not in 1..10, "Score must be between 1 and 10")

    if errors == %{} do
      existing = socket.assigns.property.inspection_summary || %{}

      new_main       = consume_upload(socket, :main_image)
      new_images     = consume_images(socket, :inspection_images)
      existing_main  = Map.get(existing, "main_image")
      existing_imgs  = Map.get(existing, "inspection_images", [])

      summary = %{
        "condition"         => params["condition"] || "Good",
        "score"             => score,
        "structural"        => params["structural"] || "",
        "roof"              => params["roof"] || "",
        "electrical"        => params["electrical"] || "",
        "plumbing"          => params["plumbing"] || "",
        "hvac"              => params["hvac"] || "",
        "repairs"           => params["repairs"] || "",
        "notes"             => params["notes"] || "",
        "main_image"        => new_main || existing_main,
        "inspection_images" => existing_imgs ++ new_images
      }

      case Ash.update(socket.assigns.property, %{inspection_summary: summary},
             action: :complete_inspection,
             authorize?: false
           ) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(
             property:   updated,
             errors:     %{},
             flash_msg:  "Report saved successfully.",
             flash_type: :ok
           )}

        {:error, err} ->
          Logger.error("complete_inspection failed: #{inspect(err)}")
          {:noreply, assign(socket, flash_msg: "Failed to save report.", flash_type: :error)}
      end
    else
      {:noreply, assign(socket, errors: errors)}
    end
  end

  def conditions, do: @conditions

  def upload_error_to_string(:too_large),      do: "File too large (max 15 MB)"
  def upload_error_to_string(:not_accepted),   do: "Only JPG, PNG, or WEBP images are accepted"
  def upload_error_to_string(:too_many_files), do: "Max 20 photos allowed"
  def upload_error_to_string(_),               do: "Upload error"

  defp consume_upload(socket, ref) do
    dest_dir = Path.join([:code.priv_dir(:bdl), "static", "uploads", "inspection_images"])
    File.mkdir_p!(dest_dir)

    try do
      results =
        consume_uploaded_entries(socket, ref, fn %{path: tmp_path}, entry ->
          ext      = Path.extname(entry.client_name)
          filename = "#{System.unique_integer([:positive])}#{ext}"
          dest     = Path.join(dest_dir, filename)
          File.cp!(tmp_path, dest)
          {:ok, "/uploads/inspection_images/#{filename}"}
        end)
      List.first(results)
    rescue
      e ->
        Logger.error("Upload consume failed for #{ref}: #{inspect(e)}")
        nil
    end
  end

  defp consume_images(socket, ref) do
    dest_dir = Path.join([:code.priv_dir(:bdl), "static", "uploads", "inspection_images"])
    File.mkdir_p!(dest_dir)

    try do
      consume_uploaded_entries(socket, ref, fn %{path: tmp_path}, entry ->
        ext      = Path.extname(entry.client_name)
        filename = "#{System.unique_integer([:positive])}#{ext}"
        dest     = Path.join(dest_dir, filename)
        File.cp!(tmp_path, dest)
        {:ok, "/uploads/inspection_images/#{filename}"}
      end)
    rescue
      e ->
        Logger.error("Image upload consume failed for #{ref}: #{inspect(e)}")
        []
    end
  end

  defp maybe_err(map, _k, false, _msg), do: map
  defp maybe_err(map, k, true, msg),    do: Map.put(map, k, msg)

  defp parse_int(nil), do: nil
  defp parse_int(""),  do: nil
  defp parse_int(v) do
    case Integer.parse(to_string(v)) do
      {n, _} -> n
      :error  -> nil
    end
  end
end
