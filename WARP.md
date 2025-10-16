# WARP.md

This file provides guidance to WARP (warp.dev) when working with code in this repository.

## Common commands

- Install deps: `mix deps.get`
- Build: `mix compile`
- Format: `mix format` (CI-style check: `mix format --check-formatted`)
- Run server: `MIX_ENV=dev mix run --no-halt`
- Run client: `mix sip.client --server 127.0.0.1 --duration 15 --user lab`
- Run tests: `mix test`
- Run a single test: `mix test test/path/to_file_test.exs:LINE`

Notes
- Test env binds to localhost and an ephemeral SIP port via `config/config.exs`.
- Use Logger for output; avoid IO.puts/IO.inspect.

## Architecture overview

High level
- Lab-only SIP server (UDP/15060) and minimal client task. Early-media dial tone (RTP PCMU) on INVITE; accepts any credentials after an initial 401.
- Supervision tree: Registry (per Call-ID), RtpPortAllocator, Registrar, DynamicSupervisor for sessions, and SipListener (UDP listener).

Key components
- SipListener (`lib/simple_sip/sip_listener.ex`)
  - Binds UDP socket (`sip_ip`, `sip_port`). Parses packets with SipCodec.
  - Handles: OPTIONS→200, REGISTER→Registrar, INVITE→Session, BYE→Session, others→501.
  - Logs new peers and request summaries (toggle via `:log_verbose`).
- Registrar (`lib/simple_sip/registrar.ex`)
  - In-memory bindings (AOR→contact, expiry). On REGISTER without auth: 401; with auth: 200 and store.
  - Periodic purge of expired bindings.
- Session (`lib/simple_sip/session.ex`)
  - One process per Call-ID (via Registry, supervised by DynamicSupervisor).
  - On INVITE: allocates RTP port via RtpPortAllocator, computes local IP, builds SDP, and starts RtpTone if client SDP includes a target. Replies 183 with SDP. On BYE: stops tone, releases port.
- RtpPortAllocator (`lib/simple_sip/rtp_port_allocator.ex`)
  - Manages RTP port range (`rtp_port_start..rtp_port_end`). Checkout/checkin API.
- RtpTone (`lib/simple_sip/rtp_tone.ex`)
  - Generates 20ms PCMU frames (350+440 Hz) and sends RTP at 20ms intervals to the client target from SDP.
- SipCodec (`lib/simple_sip/sip_codec.ex`)
  - Parses SIP messages and builds responses (200/401/183/501, REGISTER OK). Copies Via/To/From/Call-ID/CSeq, ensures To-tag. SDP build/parse helpers.
- Mix task client (`lib/mix/tasks/sip.client.ex`)
  - Sequence: REGISTER→401→REGISTER(with echoed auth)→200, INVITE with SDP, count RTP for duration, BYE. Logs RTP packet count.

Configuration (`config/config.exs`)
- Defaults: `sip_ip: {0,0,0,0}`, `sip_port: 15060`, `rtp_port_start: 20000`, `rtp_port_end: 20019`, `realm: "simple_sip"`, `log_verbose: true`.
- Test overrides (`config_env() == :test`): `sip_ip: {127,0,0,1}`, `sip_port: 0`.
