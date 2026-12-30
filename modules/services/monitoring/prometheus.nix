# Prometheus: stores the metrics that `useAlloy` collects and pushes here. It
# scrapes nothing itself and only listens on 127.0.0.1.
{
  port ? 9090,
  retentionDays ? 90,
  # The oldest data is deleted earlier when it grows past this size.
  maxSize ? "10GB",
  persistPath ? null,
}:
{ config, lib, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
in
{
  assertions = [
    {
      assertion = lib.isInt retentionDays && retentionDays > 0;
      message = "services.monitoring.usePrometheus: retentionDays must be a positive integer.";
    }
  ];

  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    inherit port;
    retentionTime = "${toString retentionDays}d";
    extraFlags = [
      "--web.enable-remote-write-receiver"
      "--storage.tsdb.retention.size=${maxSize}"
    ];
  };

  environment.persistence.${path}.directories = [
    {
      directory = "/var/lib/${config.services.prometheus.stateDir}";
      user = "prometheus";
      group = "prometheus";
      mode = "0700";
    }
  ];
}
