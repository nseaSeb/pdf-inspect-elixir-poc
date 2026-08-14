import init, { processPdf } from "@firecrawl/pdf-inspector-wasm"

// Explicit path (served from priv/static/wasm/) instead of the package's
// default `new URL(..., import.meta.url)` lookup, which breaks once esbuild
// bundles this module into a single concatenated file.
let wasmReady = init("/wasm/pdf_inspector_wasm_bg.wasm")

function toSnakeResult(r, clientProcessingTimeMs) {
  return {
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
  }
}

const WasmInspector = {
  mounted() {
    const dropzone = this.el
    const fileInput = this.el.querySelector("input[type=file]")

    const handleFiles = async (files) => {
      const file = files && files[0]
      if (!file) return

      this.pushEventTo(this.el, "wasm-start", { name: file.name })

      try {
        await wasmReady
        const bytes = new Uint8Array(await file.arrayBuffer())
        const t0 = performance.now()
        const result = processPdf(bytes)
        const elapsed = performance.now() - t0
        this.pushEventTo(this.el, "wasm-result", { result: toSnakeResult(result, elapsed) })
      } catch (err) {
        this.pushEventTo(this.el, "wasm-error", { error: String(err) })
      }
    }

    dropzone.addEventListener("dragover", (e) => {
      e.preventDefault()
      dropzone.classList.add("border-primary")
    })
    dropzone.addEventListener("dragleave", () => dropzone.classList.remove("border-primary"))
    dropzone.addEventListener("drop", (e) => {
      e.preventDefault()
      dropzone.classList.remove("border-primary")
      handleFiles(e.dataTransfer.files)
    })
    fileInput.addEventListener("change", (e) => handleFiles(e.target.files))
  }
}

export default WasmInspector
