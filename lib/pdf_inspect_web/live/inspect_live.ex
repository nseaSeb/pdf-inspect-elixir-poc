defmodule PdfInspectWeb.InspectLive do
  use PdfInspectWeb, :live_view

  alias PdfInspect.RustPort

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:result, nil)
     |> assign(:error, nil)
     |> assign(:analyzing, false)
     |> assign(:task_ref, nil)
     |> allow_upload(:pdf,
       accept: ~w(.pdf),
       max_entries: 1,
       max_file_size: 25_000_000,
       auto_upload: true,
       progress: &handle_progress/3
     )}
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :pdf, ref)}
  end

  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("reset", _params, socket) do
    {:noreply, assign(socket, result: nil, error: nil, analyzing: false)}
  end

  defp handle_progress(:pdf, entry, socket) do
    if entry.done? do
      # consume_uploaded_entry deletes the tmp file as soon as the callback
      # returns, and it runs in this LiveView process — so we copy the file
      # out first and hand the actual (slow) analysis to a Task, keeping the
      # LiveView process free to render `analyzing: true` in the meantime.
      persisted_path =
        consume_uploaded_entry(socket, entry, fn %{path: path} ->
          dest = Path.join(System.tmp_dir!(), "pdf_inspect-#{System.unique_integer([:positive])}.pdf")
          File.cp!(path, dest)
          {:ok, dest}
        end)

      task = Task.async(fn -> run_analysis(persisted_path) end)

      {:noreply, assign(socket, analyzing: true, error: nil, result: nil, task_ref: task.ref)}
    else
      {:noreply, socket}
    end
  end

  defp run_analysis(path) do
    result = RustPort.analyze(path)
    File.rm(path)
    result
  end

  @impl true
  def handle_info({ref, result}, %{assigns: %{task_ref: ref}} = socket) do
    Process.demonitor(ref, [:flush])

    socket =
      case result do
        {:ok, json} -> assign(socket, result: json, analyzing: false)
        {:error, reason} -> assign(socket, error: inspect(reason), analyzing: false)
      end

    {:noreply, assign(socket, task_ref: nil)}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{assigns: %{task_ref: ref}} = socket) do
    {:noreply,
     assign(socket, error: "analyse échouée: #{inspect(reason)}", analyzing: false, task_ref: nil)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl p-8 space-y-6">
      <h1 class="text-2xl font-bold">PDF Inspector (POC — Rust CLI via Port)</h1>
      <p class="text-sm opacity-70">
        Analyse via <code>pdf2md</code> (firecrawl/pdf-inspector), lancé en process externe (Port), pas en NIF.
      </p>

      <form phx-change="validate" phx-drop-target={@uploads.pdf.ref}>
        <div class="border-2 border-dashed rounded-lg p-10 text-center">
          <.live_file_input upload={@uploads.pdf} class="mx-auto" />
          <p class="mt-2 text-sm opacity-60">glisse-dépose un PDF ici, ou clique pour choisir</p>
        </div>
      </form>

      <div :for={entry <- @uploads.pdf.entries} class="flex items-center gap-2 text-sm">
        <span>{entry.client_name}</span>
        <progress value={entry.progress} max="100" class="w-40"></progress>
        <button phx-click="cancel-upload" phx-value-ref={entry.ref} class="text-red-600">✕</button>
        <p :for={err <- upload_errors(@uploads.pdf, entry)} class="text-red-600">{error_to_string(err)}</p>
      </div>

      <p :if={@analyzing} class="text-sm opacity-70">Analyse en cours…</p>
      <p :if={@error} class="text-red-600 text-sm">Erreur: {@error}</p>

      <div :if={@result} class="space-y-4">
        <button phx-click="reset" class="text-sm underline">Analyser un autre fichier</button>

        <dl class="grid grid-cols-2 gap-2 text-sm bg-base-200 rounded-lg p-4">
          <dt class="font-semibold">Type</dt>
          <dd>{@result["pdf_type"]}</dd>
          <dt class="font-semibold">Pages</dt>
          <dd>{@result["page_count"]}</dd>
          <dt class="font-semibold">Texte détecté</dt>
          <dd>{@result["has_text"]}</dd>
          <dt class="font-semibold">Temps de traitement</dt>
          <dd>{@result["processing_time_ms"]} ms</dd>
          <dt class="font-semibold">Pages à OCR</dt>
          <dd>{inspect(@result["pages_needing_ocr"])}</dd>
          <dt class="font-semibold">Tables détectées (pages)</dt>
          <dd>{inspect(@result["pages_with_tables"])}</dd>
          <dt class="font-semibold">Problèmes d'encodage</dt>
          <dd>{@result["has_encoding_issues"]}</dd>
        </dl>

        <div>
          <h2 class="font-semibold mb-1">Markdown extrait</h2>
          <pre class="bg-base-300 rounded-lg p-4 text-xs overflow-auto max-h-96 whitespace-pre-wrap">{@result["markdown"]}</pre>
        </div>
      </div>
    </div>
    """
  end

  defp error_to_string(:too_large), do: "fichier trop volumineux"
  defp error_to_string(:not_accepted), do: "type de fichier non accepté (PDF uniquement)"
  defp error_to_string(:too_many_files), do: "un seul fichier à la fois"
  defp error_to_string(err), do: inspect(err)
end
