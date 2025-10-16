defmodule SimpleSip.Application do
  @moduledoc false
  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting SimpleSip application")

    children = [
      {Registry, keys: :unique, name: SimpleSip.SessionRegistry},
      SimpleSip.RtpPortAllocator,
      SimpleSip.Registrar,
      {DynamicSupervisor, name: SimpleSip.SessionSupervisor, strategy: :one_for_one},
      SimpleSip.SipListener
    ]

    opts = [strategy: :one_for_one, name: SimpleSip.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
