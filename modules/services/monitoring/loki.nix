# Loki: stores the logs that `useAlloy` collects and pushes here. A single
# process that keeps everything in local files and only listens on 127.0.0.1.
{
  port ? 3100,
  grpcPort ? 9095,
  retentionDays ? 90,
  persistPath ? null,
}:
{ config, lib, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
  inherit (config.services.loki) dataDir user group;
in
{
  assertions = [
    {
      assertion = lib.isInt retentionDays && retentionDays > 0;
      message = "services.monitoring.useLoki: retentionDays must be a positive integer.";
    }
  ];

  services.loki = {
    enable = true;
    configuration = {
      auth_enabled = false;
      analytics.reporting_enabled = false;

      server = {
        http_listen_address = "127.0.0.1";
        http_listen_port = port;
        grpc_listen_address = "127.0.0.1";
        grpc_listen_port = grpcPort;
        log_level = "warn";
      };

      common = {
        # Its parts talk to each other over this address.
        instance_addr = "127.0.0.1";
        path_prefix = dataDir;
        replication_factor = 1;
        ring.kvstore.store = "inmemory";
        storage.filesystem = {
          chunks_directory = "${dataDir}/chunks";
          rules_directory = "${dataDir}/rules";
        };
      };

      schema_config.configs = [
        {
          from = "2026-01-01";
          store = "tsdb";
          object_store = "filesystem";
          schema = "v13";
          index = {
            prefix = "index_";
            period = "24h";
          };
        }
      ];

      # Without the compactor, nothing older than the retention period is deleted.
      limits_config.retention_period = "${toString (retentionDays * 24)}h";
      compactor = {
        working_directory = "${dataDir}/compactor";
        retention_enabled = true;
        delete_request_store = "filesystem";
      };
    };
  };

  environment.persistence.${path}.directories = [
    {
      directory = dataDir;
      inherit user group;
      mode = "0700";
    }
  ];
}
