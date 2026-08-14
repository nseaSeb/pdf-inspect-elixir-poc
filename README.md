# PdfInspect

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

POC glisse-dépose/téléverse un PDF et l'analyse via [firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector) (binaire Rust `pdf2md`), lancé en OS Port — pas en NIF.

![Screenshot](docs/screenshot.png)

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser (dev). En production, le serveur écoute sur le port défini par `PORT` (défaut `4001`, voir `config/runtime.exs`).

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## POC PDF Inspector

Ce POC glisse-dépose/téléverse un PDF, l'analyse via le binaire Rust `pdf2md` ([firecrawl/pdf-inspector](https://github.com/firecrawl/pdf-inspector), vendored dans `priv/rust_bin/bin/`) invoqué en OS Port (`lib/pdf_inspect/rust_port.ex`) — pas de NIF — puis affiche le résultat (type, pages, tables, markdown extrait) dans `lib/pdf_inspect_web/live/inspect_live.ex`.

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://hexdocs.pm/phoenix/overview.html
* Docs: https://hexdocs.pm/phoenix
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
