defmodule SimpleSip.SipListenerLoggingTest do
  use ExUnit.Case
  import ExUnit.CaptureLog

  setup do
    # Isolate listener on localhost and ephemeral port
    orig_ip = Application.get_env(:simple_sip, :sip_ip)
    orig_port = Application.get_env(:simple_sip, :sip_port)
    Application.put_env(:simple_sip, :sip_ip, {127,0,0,1})
    Application.put_env(:simple_sip, :sip_port, 0)

    {:ok, _} = Application.ensure_all_started(:simple_sip)

    on_exit(fn ->
      Application.stop(:simple_sip)
      if orig_ip, do: Application.put_env(:simple_sip, :sip_ip, orig_ip), else: Application.delete_env(:simple_sip, :sip_ip)
      if orig_port, do: Application.put_env(:simple_sip, :sip_port, orig_port), else: Application.delete_env(:simple_sip, :sip_port)
    end)

    :ok
  end

  test "logs new peer with user" do
    listener = Process.whereis(SimpleSip.SipListener)
    assert is_pid(listener)

    {:ok, udp} = :gen_udp.open(0, [:binary, {:active, true}])
    {:ok, {_lip, lport}} = :inet.sockname(udp)

    msg = [
      "OPTIONS sip:127.0.0.1 SIP/2.0",
      "Via: SIP/2.0/UDP 127.0.0.1;branch=z9hG4bKx",
      "From: <sip:lab@lab>",
      "To: <sip:lab@lab>",
      "Call-ID: abc1",
      "CSeq: 1 OPTIONS",
      "Content-Length: 0",
      ""
    ] |> Enum.join("\r\n")

    log = capture_log(fn ->
      send(listener, {:udp, udp, {127,0,0,1}, lport, msg})
      Process.sleep(50)
    end)

    assert log =~ "New SIP client 127.0.0.1:" <> Integer.to_string(lport)
    assert log =~ "user=lab"
  end

  test "logs registration accepted with user" do
    listener = Process.whereis(SimpleSip.SipListener)
    {:ok, udp} = :gen_udp.open(0, [:binary, {:active, true}])
    {:ok, {_lip, lport}} = :inet.sockname(udp)

    reg = [
      "REGISTER sip:127.0.0.1 SIP/2.0",
      "Via: SIP/2.0/UDP 127.0.0.1;branch=z9hG4bKx",
      "From: <sip:lab@lab>",
      "To: <sip:lab@lab>",
      "Call-ID: abc2",
      "CSeq: 1 REGISTER",
      "Contact: <sip:lab:5060@127.0.0.1>",
      "Authorization: Digest username=\"lab\"",
      "Content-Length: 0",
      ""
    ] |> Enum.join("\r\n")

    log = capture_log(fn ->
      send(listener, {:udp, udp, {127,0,0,1}, lport, reg})
      Process.sleep(50)
    end)

    assert log =~ "SIP registered user=lab"
  end

  test "logs session start and end with user and call-id" do
    listener = Process.whereis(SimpleSip.SipListener)
    {:ok, udp} = :gen_udp.open(0, [:binary, {:active, true}])
    {:ok, {_lip, lport}} = :inet.sockname(udp)

    sdp = [
      "v=0",
      "o=client 0 0 IN IP4 127.0.0.1",
      "s=-",
      "c=IN IP4 127.0.0.1",
      "t=0 0",
      "m=audio 30000 RTP/AVP 0",
      "a=rtpmap:0 PCMU/8000",
      "a=ptime:20"
    ] |> Enum.join("\r\n")

    invite = [
      "INVITE sip:127.0.0.1 SIP/2.0",
      "Via: SIP/2.0/UDP 127.0.0.1;branch=z9hG4bKy",
      "From: <sip:lab@lab>",
      "To: <sip:lab@lab>",
      "Call-ID: abc3",
      "CSeq: 2 INVITE",
      "Content-Type: application/sdp",
      "Content-Length: " <> Integer.to_string(byte_size(sdp)),
      "",
      sdp
    ] |> Enum.join("\r\n")

    bye = [
      "BYE sip:127.0.0.1 SIP/2.0",
      "Via: SIP/2.0/UDP 127.0.0.1;branch=z9hG4bKz",
      "From: <sip:lab@lab>",
      "To: <sip:lab@lab>;tag=srvr",
      "Call-ID: abc3",
      "CSeq: 3 BYE",
      "Content-Length: 0",
      ""
    ] |> Enum.join("\r\n")

    log = capture_log(fn ->
      send(listener, {:udp, udp, {127,0,0,1}, lport, invite})
      Process.sleep(50)
      send(listener, {:udp, udp, {127,0,0,1}, lport, bye})
      Process.sleep(50)
    end)

    assert log =~ "SIP session started user=lab call-id=abc3"
    assert log =~ "SIP session ended user=lab call-id=abc3"
  end
end
