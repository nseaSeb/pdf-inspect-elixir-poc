import { createHook } from "@nseaprotector/acme-script"
import init, { processPdf } from "@firecrawl/pdf-inspector-wasm"

// Explicit path (served from priv/static/wasm/) instead of the package's
// default `new URL(..., import.meta.url)` lookup, which breaks once esbuild
// bundles this module into a single concatenated file.
let wasmReady = init("/wasm/pdf_inspector_wasm_bg.wasm")

const toSnakeResult = (r, clientProcessingTimeMs) => ({
  pdf_type: r.pdfType,
  markdown: r.markdown,
  page_count: r.pageCount,
  processing_time_ms: r.processingTimeMs,
  pages_needing_ocr: r.pagesNeedingOcr,
  title: r.title,
  confidence: r.confidence,
  is_complex: r.layout?.isComplex,
  pages_with_tables: r.layout?.pagesWithTables,
  pages_with_columns: r.layout?.pagesWithColumns,
  has_encoding_issues: r.hasEncodingIssues,
  client_processing_time_ms: Math.round(clientProcessingTimeMs)
})

// Drag&drop/pick a PDF, run it through pdf-inspector compiled to WASM,
// entirely in the browser — only the JSON result is pushed to the LiveView,
// the PDF bytes themselves never leave the tab.
// heex:
//   <div id="wasm-dropzone" phx-hook="WasmInspector" phx-update="ignore">
//     <input type="file" accept=".pdf" />
//   </div>
export const WasmInspector = createHook({
  mounted(ctx) {
    const fileInput = this.el.querySelector("input[type=file]")

    const analyze = async (files) => {
      const file = files && files[0]
      if (!file) return

      ctx.pushTo(this.el, "wasm-start", { name: file.name })

      try {
        await wasmReady
        const bytes = new Uint8Array(await file.arrayBuffer())
        const t0 = performance.now()
        const result = processPdf(bytes)
        const elapsed = performance.now() - t0
        ctx.pushTo(this.el, "wasm-result", { result: toSnakeResult(result, elapsed) })
      } catch (err) {
        ctx.pushTo(this.el, "wasm-error", { error: String(err) })
      }
    }

    // Listeners are scoped to this.el and its descendant input, both
    // garbage-collected with the node on destroy — no manual cleanup needed
    // (unlike document/window-level listeners, e.g. acmescript's ClickOutside).
    this.el.addEventListener("dragover", (e) => {
      e.preventDefault()
      this.el.classList.add("border-primary")
    })
    this.el.addEventListener("dragleave", () => this.el.classList.remove("border-primary"))
    this.el.addEventListener("drop", (e) => {
      e.preventDefault()
      this.el.classList.remove("border-primary")
      analyze(e.dataTransfer.files)
    })
    fileInput.addEventListener("change", (e) => analyze(e.target.files))
  }
})
