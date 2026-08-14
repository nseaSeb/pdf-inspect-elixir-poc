defmodule PdfInspectWeb.InspectLive do
  use PdfInspectWeb, :live_view

  alias PdfInspect.RustPort

  @tabs [
    %{
      id: "markdown",
      label: "Markdown",
      mode: :markdown,
      description:
        "Full text extraction converted to structured Markdown (headings, tables, lists) via the pdf2md CLI, run server-side as an OS Port."
    },
    %{
      id: "detect",
      label: "Detect only",
      mode: :detect,
      description:
        "Fast classification only (TextBased / Scanned / ImageBased / Mixed) via detect-pdf, no text extraction — the ~10-50ms routing check the library is built for."
    },
    %{
      id: "items",
      label: "Positioned items",
      mode: :items,
      description:
        "Per-item text extraction with X/Y coordinates and font metadata via pdf2md --items-json — useful for custom rendering instead of Markdown."
    },
    %{
      id: "layout",
      label: "Detect + layout",
      mode: :detect_layout,
      description:
        "Classification plus table/column layout analysis via detect-pdf --analyze, without full Markdown conversion."
    },
    %{
      id: "wasm",
      label: "WASM (in-browser)",
      mode: :wasm,
      description:
        "Same processPdf() call, but compiled to WebAssembly and run entirely in your browser — the PDF bytes never leave the tab, no server round-trip."
    }
  ]

  @server_tab_ids Enum.map(@tabs, & &1.id) -- ["wasm"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:tabs, @tabs)
     |> assign(:active_tab, "markdown")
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
  def handle_event("switch-tab", %{"tab" => tab_id}, socket) when tab_id in @server_tab_ids do
    {:noreply, assign(socket, active_tab: tab_id, result: nil, error: nil, analyzing: false)}
  end

  def handle_event("switch-tab", %{"tab" => "wasm"}, socket) do
    {:noreply, assign(socket, active_tab: "wasm", result: nil, error: nil, analyzing: false)}
  end

  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :pdf, ref)}
  end

  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("reset", _params, socket) do
    {:noreply, assign(socket, result: nil, error: nil, analyzing: false)}
  end

  def handle_event("wasm-start", _params, socket) do
    {:noreply, assign(socket, analyzing: true, error: nil, result: nil)}
  end

  def handle_event("wasm-result", %{"result" => result}, socket) do
    {:noreply, assign(socket, result: result, analyzing: false)}
  end

  def handle_event("wasm-error", %{"error" => error}, socket) do
    {:noreply, assign(socket, error: error, analyzing: false)}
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

      mode = tab_mode(socket.assigns.active_tab)
      task = Task.async(fn -> run_analysis(persisted_path, mode) end)

      {:noreply, assign(socket, analyzing: true, error: nil, result: nil, task_ref: task.ref)}
    else
      {:noreply, socket}
    end
  end

  defp run_analysis(path, mode) do
    result = RustPort.analyze(path, mode)
    File.rm(path)
    result
  end

  defp tab_mode(tab_id), do: Enum.find(@tabs, &(&1.id == tab_id)).mode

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
     assign(socket, error: "analysis failed: #{inspect(reason)}", analyzing: false, task_ref: nil)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl p-8 space-y-6">
      <h1 class="text-2xl font-bold">PDF Inspector (POC — Rust CLI via Port)</h1>

      <nav class="flex flex-wrap gap-2 border-b border-base-300 pb-2">
        <button
          :for={tab <- @tabs}
          phx-click="switch-tab"
          phx-value-tab={tab.id}
          class={[
            "px-3 py-1.5 rounded-t-lg text-sm font-medium",
            if(@active_tab == tab.id, do: "bg-base-200 border-b-2 border-primary", else: "opacity-60 hover:opacity-100")
          ]}
        >
          {tab.label}
        </button>
      </nav>

      <p class="text-sm opacity-70 bg-base-200 rounded-lg p-3">
        {Enum.find(@tabs, &(&1.id == @active_tab)).description}
      </p>

      <div :if={@active_tab in ~w(markdown detect items layout)}>
        <form phx-change="validate" phx-drop-target={@uploads.pdf.ref}>
          <div class="border-2 border-dashed rounded-lg p-10 text-center">
            <.live_file_input upload={@uploads.pdf} class="mx-auto" />
            <p class="mt-2 text-sm opacity-60">drag & drop a PDF here, or click to choose one</p>
          </div>
        </form>

        <div :for={entry <- @uploads.pdf.entries} class="flex items-center gap-2 text-sm mt-2">
          <span>{entry.client_name}</span>
          <progress value={entry.progress} max="100" class="w-40"></progress>
          <button phx-click="cancel-upload" phx-value-ref={entry.ref} class="text-red-600">✕</button>
          <p :for={err <- upload_errors(@uploads.pdf, entry)} class="text-red-600">{error_to_string(err)}</p>
        </div>
      </div>

      <div :if={@active_tab == "wasm"} id="wasm-dropzone" phx-hook="WasmInspector" phx-update="ignore">
        <div class="border-2 border-dashed rounded-lg p-10 text-center">
          <input type="file" accept=".pdf" class="mx-auto" />
          <p class="mt-2 text-sm opacity-60">drag & drop a PDF here, or click to choose one — processed locally, nothing uploaded</p>
        </div>
      </div>

      <p :if={@analyzing} class="text-sm opacity-70">Analyzing…</p>
      <p :if={@error} class="text-red-600 text-sm">Error: {@error}</p>

      <div :if={@result} class="space-y-4">
        <button phx-click="reset" class="text-sm underline">Analyze another file</button>

        <div :if={@active_tab == "items"}>
          <p class="text-sm opacity-70 mb-2">
            {@result["total_items"]} items ({@result["underlined_count"]} underlined) — showing first 200
          </p>
          <div class="overflow-auto max-h-96 rounded-lg border border-base-300">
            <table class="table table-xs">
              <thead>
                <tr>
                  <th>Page</th>
                  <th>Text</th>
                  <th>X</th>
                  <th>Y</th>
                  <th>Font</th>
                  <th>Size</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={item <- Enum.take(@result["items"] || [], 200)}>
                  <td>{item["page"]}</td>
                  <td class="max-w-xs truncate">{item["text"]}</td>
                  <td>{item["x"]}</td>
                  <td>{item["y"]}</td>
                  <td>{item["font"]}</td>
                  <td>{item["font_size"]}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>

        <dl :if={@active_tab != "items"} class="grid grid-cols-2 gap-2 text-sm bg-base-200 rounded-lg p-4">
          <%= for {key, label} <- result_fields(@active_tab) do %>
            <%= if Map.has_key?(@result, key) do %>
              <dt class="font-semibold">{label}</dt>
              <dd>{format_value(@result[key])}</dd>
            <% end %>
          <% end %>
        </dl>

        <div :if={@result["markdown"]}>
          <h2 class="font-semibold mb-1">Extracted markdown</h2>
          <pre class="bg-base-300 rounded-lg p-4 text-xs overflow-auto max-h-96 whitespace-pre-wrap">{@result["markdown"]}</pre>
        </div>
      </div>
    </div>
    """
  end

  defp result_fields("markdown") do
    [
      {"pdf_type", "Type"},
      {"page_count", "Pages"},
      {"has_text", "Text detected"},
      {"processing_time_ms", "Processing time (ms)"},
      {"pages_needing_ocr", "Pages needing OCR"},
      {"pages_with_tables", "Pages with tables"},
      {"has_encoding_issues", "Encoding issues"}
    ]
  end

  defp result_fields("detect") do
    [
      {"pdf_type", "Type"},
      {"page_count", "Pages"},
      {"pages_sampled", "Pages sampled"},
      {"pages_with_text", "Pages with text"},
      {"confidence", "Confidence"},
      {"title", "Title"},
      {"ocr_recommended", "OCR recommended"},
      {"pages_needing_ocr", "Pages needing OCR"},
      {"detection_time_ms", "Detection time (ms)"}
    ]
  end

  defp result_fields("layout") do
    [
      {"pdf_type", "Type"},
      {"page_count", "Pages"},
      {"is_complex", "Complex layout"},
      {"pages_with_tables", "Pages with tables"},
      {"pages_with_columns", "Pages with columns"},
      {"pages_needing_ocr", "Pages needing OCR"},
      {"detection_time_ms", "Detection time (ms)"}
    ]
  end

  defp result_fields("wasm") do
    [
      {"pdf_type", "Type"},
      {"page_count", "Pages"},
      {"title", "Title"},
      {"confidence", "Confidence"},
      {"is_complex", "Complex layout"},
      {"pages_with_tables", "Pages with tables"},
      {"pages_with_columns", "Pages with columns"},
      {"pages_needing_ocr", "Pages needing OCR"},
      {"has_encoding_issues", "Encoding issues"},
      {"processing_time_ms", "Rust processing time (ms)"},
      {"client_processing_time_ms", "Total client time (ms)"}
    ]
  end

  defp format_value(value) when is_list(value), do: inspect(value)
  defp format_value(value), do: value

  defp error_to_string(:too_large), do: "file too large"
  defp error_to_string(:not_accepted), do: "file type not accepted (PDF only)"
  defp error_to_string(:too_many_files), do: "only one file at a time"
  defp error_to_string(err), do: inspect(err)
end
