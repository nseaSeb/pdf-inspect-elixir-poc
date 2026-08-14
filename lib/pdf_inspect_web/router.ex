defmodule PdfInspectWeb.Router do
  use PdfInspectWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PdfInspectWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PdfInspectWeb do
    pipe_through :browser

    live "/", InspectLive
  end

  # Other scopes may use custom stacks.
  # scope "/api", PdfInspectWeb do
  #   pipe_through :api
  # end
end
