defmodule SimpleSip.SipCodecTest do
  use ExUnit.Case, async: true

  test "parse and build 401 then 200 for register" do
    msg = [
      "REGISTER sip:127.0.0.1 SIP/2.0",
      "Via: SIP/2.0/UDP 127.0.0.1;branch=z9hG4bKabc",
      "From: <sip:lab@lab>",
      "To: <sip:lab@lab>",
      "Call-ID: abc123",
      "CSeq: 1 REGISTER",
      "Content-Length: 0",
      ""
    ] |> Enum.join("\r\n")

    {:ok, parsed} = SimpleSip.SipCodec.parse_message(msg)
    resp1 = SimpleSip.SipCodec.build_401(parsed)
    assert resp1 =~ "401 Unauthorized"

    resp2 = SimpleSip.SipCodec.build_register_ok(parsed)
    assert resp2 =~ "200 OK"
  end

  test "sdp roundtrip helpers" do
    sdp = SimpleSip.SipCodec.sdp_for_rtp({127,0,0,1}, 20000)
    assert sdp =~ "m=audio 20000 RTP/AVP 0"
    assert {{127,0,0,1},20000} = SimpleSip.SipCodec.parse_sdp_rtp_target(sdp)
  end
end
