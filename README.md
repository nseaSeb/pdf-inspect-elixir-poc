# PdfInspect

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

POC drag-and-drop/upload a PDF and analyze it via [firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector) (Rust) — several modes, one running as an OS Port server-side and another in WebAssembly 100% client-side. See the [POC section](#poc-pdf-inspector) below.

![Screenshot](docs/screenshot.png)

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser (dev). In production, the server listens on the port defined by `PORT` (default `4001`, see `config/runtime.exs`).

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## POC PDF Inspector

This POC drag-and-drop/upload a PDF and analyzes it via [firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector), with a 5-tab navbar exposing different ways to use the lib (`lib/pdf_inspect_web/live/inspect_live.ex`):

* **Markdown** — full extraction into structured Markdown (`pdf2md --json`)
* **Detect only** — fast classification without extraction (`detect-pdf --json`)
* **Positioned items** — text items positioned X/Y + font (`pdf2md --items-json`)
* **Detect + layout** — classification + tables/columns without markdown (`detect-pdf --analyze --json`)
* **WASM (in-browser)** — same calls, but compiled to WebAssembly and run 100% client-side (`@firecrawl/pdf-inspector-wasm`), the PDF never leaves the tab

The first 4 tabs run server-side: Rust binaries vendored in `priv/rust_bin/bin/` (via `cargo install pdf-inspector --root ./priv/rust_bin`, not committed — arch/OS-dependent), invoked as an OS Port (`lib/pdf_inspect/rust_port.ex`) — no NIF.

The WASM tab runs entirely client-side: a JS hook (`assets/js/hooks/wasm_inspector.js`) loads `pdf_inspector_wasm_bg.wasm` (served from `priv/static/wasm/`, committed — portable, no recompilation needed) and runs `processPdf()` in the browser; only the JSON result (not the PDF) is sent back to the LiveView via `pushEventTo`.

### Local Rust binary setup (arch-dependent, not committed)

```bash
cargo install pdf-inspector --root ./priv/rust_bin
```

### Local WASM package setup (if `assets/node_modules` is absent)

```bash
npm install --prefix assets
```

The file `priv/static/wasm/pdf_inspector_wasm_bg.wasm` is already committed — only regenerate it if the package version changes:

```bash
cp assets/node_modules/@firecrawl/pdf-inspector-wasm/pdf_inspector_wasm_bg.wasm priv/static/wasm/
```

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://hexdocs.pm/phoenix/overview.html
* Docs: https://hexdocs.pm/phoenix
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
