# SimpleSip

A minimal lab-only SIP server and client for dial-tone testing. It accepts any credentials, allows unlimited sessions per user, and sends early-media dial tone via RTP (PCMU).

- Transport: UDP only
- SIP port: 15060
- RTP ports: 20000–20019 (server); client selects its own local port
- Methods: REGISTER, INVITE (183 early media), BYE, OPTIONS
- Auth: 401 once, then accept any Authorization

## Run the server

- Start the application:

```
MIX_ENV=dev mix run --no-halt
```

The server listens on 0.0.0.0:15060 and will generate RTP dial tone to the IP/port offered by the client SDP.

### Logging

Server will log when:
- A new SIP peer (IP:port) is first seen
- SIP requests are processed (method, user, call-id)
- A user registers successfully
- A session starts (INVITE) and ends (BYE)

Example log lines:

```
[info] SIP UDP listener started on 0.0.0.0:15060
[info] New SIP client 127.0.0.1:54321 user=lab
[info] SIP REGISTER from 127.0.0.1:54321 user=lab call-id=abc123
[info] SIP registered user=lab contact=<sip:lab:5060@127.0.0.1>
[info] SIP INVITE from 127.0.0.1:54321 user=lab call-id=abc123
[info] SIP session started user=lab call-id=abc123 peer=127.0.0.1:54321
[info] SIP BYE from 127.0.0.1:54321 user=lab call-id=abc123
[info] SIP session ended user=lab call-id=abc123
```

To reduce per-message verbosity, set in config/config.exs:

```
config :simple_sip, log_verbose: false
```

## Run the client

- Run a test call for 15 seconds against localhost without starting the server from the task:

```
mix sip.client --server 127.0.0.1 --duration 15 --user lab
```

- You can run the server separately as shown above. The client Mix task no longer boots the server automatically.

The client registers, sends an INVITE with SDP, receives 183, and counts incoming RTP packets while playing no audio.

## Notes

- Lab use only. Not a real SIP server. No NAT traversal, no TLS, IPv4 only.
- Use Logger for output; avoid IO.puts/IO.inspect.
