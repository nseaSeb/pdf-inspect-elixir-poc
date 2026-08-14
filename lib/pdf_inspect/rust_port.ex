defmodule PdfInspect.RustPort do
  @moduledoc """
  Invoke the `pdf2md` Rust CLI (from firecrawl/pdf-inspector) via an OS Port —
  no NIF, no persistent process: one Port per call, closed when the CLI exits.
  """

  @bin_path Path.join([:code.priv_dir(:pdf_inspect), "rust_bin", "bin", "pdf2md"])
  @timeout_ms 15_000
  @max_output_bytes 20_000_000

  @spec analyze(Path.t()) :: {:ok, map()} | {:error, term()}
  def analyze(pdf_path) when is_binary(pdf_path) do
    port =
      Port.open({:spawn_executable, @bin_path}, [
        :binary,
        :exit_status,
        args: [pdf_path, "--json"]
      ])

    collect(port, "")
  rescue
    e -> {:error, {:spawn_failed, e}}
  end

  defp collect(port, acc) do
    receive do
      {^port, {:data, chunk}} ->
        acc = acc <> chunk

        if byte_size(acc) > @max_output_bytes do
          kill(port)
          {:error, :output_too_large}
        else
          collect(port, acc)
        end

      {^port, {:exit_status, 0}} ->
        Jason.decode(acc)

      {^port, {:exit_status, status}} ->
        {:error, {:exit_status, status, acc}}
    after
      @timeout_ms ->
        kill(port)
        {:error, :timeout}
    end
  end

  # Port.close/1 stops Erlang from reading the port, but leaves the OS
  # child process running — must SIGKILL it separately to avoid orphans.
  defp kill(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, os_pid} -> System.cmd("kill", ["-9", to_string(os_pid)])
      nil -> :ok
    end

    Port.close(port)
  rescue
    ArgumentError -> :ok
  end
end
