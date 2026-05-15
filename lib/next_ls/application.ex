defmodule NextLS.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @loopback_epmd_address "127.0.0.1"
  @loopback_distribution_interface {127, 0, 0, 1}

  @impl true
  def start(_type, _args) do
    if Application.get_env(:next_ls, :otel, false) do
      NextLS.OpentelemetrySchematic.setup()
      NextLS.OpentelemetryGenLSP.setup()
    end

    bind_distribution_to_loopback()

    case System.cmd("epmd", ["-daemon"],
           env: [{"ERL_EPMD_ADDRESS", @loopback_epmd_address}],
           stderr_to_stdout: true
         ) do
      {_, 0} ->
        :ok

      {output, code} ->
        IO.warn("Failed to start epmd! Exited with code=#{code} and output=#{output}")

        raise "Failed to start epmd!"
    end

    Node.start(:"next-ls-#{System.system_time()}", :shortnames)

    children = [NextLS.LSPSupervisor]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: NextLS.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp bind_distribution_to_loopback do
    System.put_env("ERL_EPMD_ADDRESS", @loopback_epmd_address)
    Application.put_env(:kernel, :inet_dist_use_interface, @loopback_distribution_interface)
  end
end
