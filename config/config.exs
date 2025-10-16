import Config

config :simple_sip,
  sip_ip: {0, 0, 0, 0},
  sip_port: 15060,
  rtp_port_start: 20000,
  rtp_port_end: 20019,
  realm: "simple_sip",
  log_verbose: true

# Test environment overrides: bind ephemeral port and localhost only
if config_env() == :test do
  config :simple_sip,
    sip_ip: {127, 0, 0, 1},
    sip_port: 0
end
