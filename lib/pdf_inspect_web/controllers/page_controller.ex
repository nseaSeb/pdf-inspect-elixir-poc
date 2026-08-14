defmodule PdfInspectWeb.PageController do
  use PdfInspectWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
