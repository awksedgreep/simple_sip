defmodule SimpleSip.SipListener do
  use GenServer
  require Logger

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    ip = Application.get_env(:simple_sip, :sip_ip, {0, 0, 0, 0})
    port = Application.get_env(:simple_sip, :sip_port, 15060)

    {:ok, socket} = :gen_udp.open(port, [
      :binary,
      {:ip, ip},
      {:active, true},
      {:reuseaddr, true}
    ])

    Logger.info("SIP UDP listener started on #{:inet.ntoa(ip)}:#{port}")
    state = %{socket: socket, peers: MapSet.new()}
    {:ok, state}
  end

  @impl true
  def handle_info({:udp, socket, ip, port, packet}, %{peers: peers} = state) do
    peer = {ip, port}

    case SimpleSip.SipCodec.parse_message(packet) do
      {:ok, msg} ->
        user = extract_user(msg)
        peer_str = peer_string(ip, port)

        new_peers =
          if MapSet.member?(peers, peer) do
            peers
          else
            Logger.info("New SIP client #{peer_str} user=#{user || "-"}")
            MapSet.put(peers, peer)
          end

        method = elem(msg.start_line, 0)
        call_id = SimpleSip.SipCodec.call_id(msg)

        if Application.get_env(:simple_sip, :log_verbose, true) do
          Logger.info("SIP #{method} from #{peer_str} user=#{user || "-"} call-id=#{call_id || "-"}")
        end

        handle_message(socket, peer, msg)
        {:noreply, %{state | peers: new_peers}}

      {:error, reason} ->
        Logger.debug("Failed to parse SIP: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  defp handle_message(socket, peer, %{start_line: {method, _uri, _ver}} = msg) do
    case method do
      "OPTIONS" ->
        reply = SimpleSip.SipCodec.build_options_ok(msg)
        send_packet(socket, peer, reply)

      "REGISTER" ->
        reply = SimpleSip.Registrar.handle_register(msg)
        send_packet(socket, peer, reply)

      "INVITE" ->
        {:ok, reply} = SimpleSip.Session.handle_invite(msg, peer)
        send_packet(socket, peer, reply)

      "BYE" ->
        reply = SimpleSip.Session.handle_bye(msg)
        send_packet(socket, peer, reply)

      "CANCEL" ->
        reply = SimpleSip.SipCodec.build_200(msg)
        send_packet(socket, peer, reply)

      other ->
        Logger.debug("Unhandled method #{other}")
        send_packet(socket, peer, SimpleSip.SipCodec.build_501(msg))
    end
  end

  defp send_packet(socket, {ip, port}, payload) do
    :gen_udp.send(socket, ip, port, payload)
  end

  defp peer_string(ip, port), do: to_string(:inet.ntoa(ip)) <> ":" <> Integer.to_string(port)

  defp extract_user(msg) do
    # Prefer From header, fallback to To
    src = SimpleSip.SipCodec.from(msg) || SimpleSip.SipCodec.to(msg) || ""
    case Regex.run(~r/sip:([^@>;\s]+)/, src) do
      [_, user] -> user
      _ -> nil
    end
  end
end
