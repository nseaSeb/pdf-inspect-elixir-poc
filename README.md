# PdfInspect

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

POC glisse-dépose/téléverse un PDF et l'analyse via [firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector) (Rust) — plusieurs modes, dont un tournant en OS Port côté serveur et un autre en WebAssembly 100% côté navigateur. Voir la [section POC](#poc-pdf-inspector) ci-dessous.

![Screenshot](docs/screenshot.png)

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser (dev). En production, le serveur écoute sur le port défini par `PORT` (défaut `4001`, voir `config/runtime.exs`).

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## POC PDF Inspector

Ce POC glisse-dépose/téléverse un PDF et l'analyse via [firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector), avec une navbar à 5 onglets exposant différentes façons d'utiliser la lib (`lib/pdf_inspect_web/live/inspect_live.ex`) :

* **Markdown** — extraction complète en Markdown structuré (`pdf2md --json`)
* **Detect only** — classification rapide sans extraction (`detect-pdf --json`)
* **Positioned items** — items texte positionnés X/Y + police (`pdf2md --items-json`)
* **Detect + layout** — classification + tables/colonnes sans markdown (`detect-pdf --analyze --json`)
* **WASM (in-browser)** — mêmes appels, mais compilés en WebAssembly et exécutés 100% côté navigateur (`@firecrawl/pdf-inspector-wasm`), le PDF ne quitte jamais l'onglet

Les 4 premiers onglets tournent côté serveur : binaires Rust vendored dans `priv/rust_bin/bin/` (via `cargo install pdf-inspector --root ./priv/rust_bin`, non commité — arch/OS-dépendant), invoqués en OS Port (`lib/pdf_inspect/rust_port.ex`) — pas de NIF.

L'onglet WASM tourne entièrement côté client : hook JS (`assets/js/hooks/wasm_inspector.js`) qui charge `pdf_inspector_wasm_bg.wasm` (servi depuis `priv/static/wasm/`, commité — portable, pas de recompilation nécessaire) et exécute `processPdf()` dans le navigateur ; seul le résultat JSON (pas le PDF) est renvoyé à la LiveView via `pushEventTo`.

### Setup local du binaire Rust (arch-dépendant, non commité)

```bash
cargo install pdf-inspector --root ./priv/rust_bin
```

### Setup local du package WASM (si `assets/node_modules` absent)

```bash
npm install --prefix assets
```

Le fichier `priv/static/wasm/pdf_inspector_wasm_bg.wasm` est déjà commité — à ne régénérer que si la version du package change :

```bash
cp assets/node_modules/@firecrawl/pdf-inspector-wasm/pdf_inspector_wasm_bg.wasm priv/static/wasm/
```

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://hexdocs.pm/phoenix/overview.html
* Docs: https://hexdocs.pm/phoenix
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
