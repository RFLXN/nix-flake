# Grafana Alloy: collects the metrics and logs of this machine and pushes them
# to Prometheus (`usePrometheus`) and Loki (`useLoki`).
#
# Metrics, by their `job` label:
# - host: CPU, memory, disks, network, sensors and systemd services
# - containers (`enableDocker`): one set per container, with the labels `name`
#   and `project` (the Compose project)
# - smart (`enableSmart`): the health and wear of the disks
#
# Logs, by their `job` label:
# - journal: the whole systemd journal, with the labels `unit`, `scope` (system
#   or user), `transport` and `level`. A message of systemd about a unit is
#   filed under that unit.
# - containers: the output of every container, with the labels `container` and
#   `project`. It is read through Docker, so it does not matter which logging
#   driver a container uses, and it outlives the container.
#
# `dropContainerLogs` leaves out lines that are only noise. Each entry names a
# `container` and an RE2 `expression`.
{
  prometheusUrl ? "http://127.0.0.1:9090",
  lokiUrl ? "http://127.0.0.1:3100",
  enableDocker ? true,
  enableSmart ? true,
  dropContainerLogs ? [ ],
  persistPath ? null,
}:
{ config, lib, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
  dataDir = "/var/lib/alloy";
  smartPort = config.services.prometheus.exporters.smartctl.port;

  # Alloy takes the same string escapes as JSON.
  str = builtins.toJSON;

  # Older lines are not sent. Alloy reads a container's log from the beginning
  # when it first sees the container, and Loki would reject what is a week old.
  maxAge = "24h";

  hostConfig = ''
    prometheus.remote_write "default" {
      endpoint {
        url = ${str "${prometheusUrl}/api/v1/write"}
      }
    }

    loki.write "default" {
      endpoint {
        url = ${str "${lokiUrl}/loki/api/v1/push"}
      }
    }

    prometheus.exporter.unix "host" {
      enable_collectors = ["systemd"]

      // Docker makes these anew for every container and network.
      netclass {
        ignored_devices = "^(veth|br-).*"
      }
      netdev {
        device_exclude = "^(veth|br-).*"
      }
      systemd {
        unit_include = ".+\\.service"
      }
    }

    discovery.relabel "host" {
      targets = prometheus.exporter.unix.host.targets
      rule {
        target_label = "job"
        replacement  = "host"
      }
    }

    prometheus.scrape "host" {
      targets         = discovery.relabel.host.output
      scrape_interval = "30s"
      forward_to      = [prometheus.remote_write.default.receiver]
    }

    loki.relabel "journal" {
      forward_to = []

      ${lib.optionalString enableDocker ''
        // Comes from loki.source.docker, whatever the logging driver is.
        rule {
          source_labels = ["__journal_container_name"]
          regex         = ".+"
          action        = "drop"
        }
      ''}
      rule {
        target_label = "scope"
        replacement  = "system"
      }
      rule {
        source_labels = ["__journal__systemd_user_unit"]
        regex         = ".+"
        target_label  = "scope"
        replacement   = "user"
      }
      rule {
        source_labels = ["__journal_user_unit"]
        regex         = ".+"
        target_label  = "scope"
        replacement   = "user"
      }

      // The last match wins. Scopes are left out, because every login, agent
      // and container has one of its own.
      rule {
        source_labels = ["__journal__systemd_unit"]
        regex         = "(.+\\.service)"
        target_label  = "unit"
      }
      rule {
        source_labels = ["__journal__systemd_user_unit"]
        regex         = "(.+\\.service)"
        target_label  = "unit"
      }
      rule {
        source_labels = ["__journal_unit"]
        regex         = "(.+\\.service)"
        target_label  = "unit"
      }
      rule {
        source_labels = ["__journal_user_unit"]
        regex         = "(.+\\.service)"
        target_label  = "unit"
      }
      // One stream for all instances of a template.
      rule {
        source_labels = ["unit"]
        regex         = "([^@]+@).+(\\.service)"
        target_label  = "unit"
        replacement   = "$1$2"
      }

      rule {
        source_labels = ["__journal__transport"]
        target_label  = "transport"
      }
      rule {
        source_labels = ["__journal_priority_keyword"]
        target_label  = "level"
      }
      rule {
        source_labels = ["__journal_syslog_identifier"]
        target_label  = "identifier"
      }
    }

    loki.source.journal "default" {
      max_age       = ${str maxAge}
      labels        = { job = "journal" }
      relabel_rules = loki.relabel.journal.rules
      forward_to    = [loki.process.journal.receiver]
    }

    loki.process "journal" {
      forward_to = [loki.write.default.receiver]

      // Has too many values for a label.
      stage.structured_metadata {
        values = { identifier = "" }
      }
    }
  '';

  dockerConfig = ''
    prometheus.exporter.cadvisor "containers" {
      docker_only                = true
      // Shorter than the scrape interval, or some scrapes find no new values.
      housekeeping_interval      = "15s"
      allow_dynamic_housekeeping = false
      enabled_metrics            = ["cpu", "memory", "network", "diskIO", "oom_event"]

      store_container_labels     = false
      allowlisted_container_labels = ["com.docker.compose.project"]
    }

    discovery.relabel "containers" {
      targets = prometheus.exporter.cadvisor.containers.targets
      rule {
        target_label = "job"
        replacement  = "containers"
      }
    }

    prometheus.scrape "containers" {
      targets         = discovery.relabel.containers.output
      scrape_interval = "30s"
      forward_to      = [prometheus.relabel.containers.receiver]
    }

    prometheus.relabel "containers" {
      forward_to = [prometheus.remote_write.default.receiver]

      // The root cgroup, which the host metrics already cover.
      rule {
        source_labels = ["__name__", "name"]
        regex         = "container_.+;"
        action        = "drop"
      }
      rule {
        source_labels = ["container_label_com_docker_compose_project"]
        target_label  = "project"
      }
      // Without the ID, a new container continues the series of the old one.
      rule {
        regex  = "id|container_label_.+"
        action = "labeldrop"
      }
    }

    discovery.docker "containers" {
      host             = "unix:///var/run/docker.sock"
      refresh_interval = "10s"
    }

    discovery.relabel "container_logs" {
      targets = discovery.docker.containers.targets
      rule {
        source_labels = ["__meta_docker_container_name"]
        regex         = "/(.+)"
        target_label  = "container"
      }
      rule {
        source_labels = ["__meta_docker_container_label_com_docker_compose_project"]
        target_label  = "project"
      }
    }

    loki.source.docker "containers" {
      host       = "unix:///var/run/docker.sock"
      targets    = discovery.relabel.container_logs.output
      labels     = { job = "containers" }
      forward_to = [loki.process.containers.receiver]
    }

    loki.process "containers" {
      forward_to = [loki.write.default.receiver]

      stage.drop {
        older_than          = ${str maxAge}
        drop_counter_reason = "too old"
      }
      ${lib.concatMapStrings (drop: ''
        stage.match {
          selector = ${str "{container=${str drop.container}}"}
          stage.drop {
            expression          = ${str drop.expression}
            drop_counter_reason = "noise"
          }
        }
      '') dropContainerLogs}
    }
  '';

  smartConfig = ''
    prometheus.scrape "smart" {
      targets = [{
        __address__ = ${str "127.0.0.1:${toString smartPort}"},
        job         = "smart",
        instance    = constants.hostname,
      }]
      scrape_interval = "60s"
      forward_to      = [prometheus.remote_write.default.receiver]
    }
  '';
in
{
  assertions = [
    {
      assertion = !enableDocker || config.virtualisation.docker.enable;
      message = "services.monitoring.useAlloy: enableDocker reads the system Docker daemon, which services.useDocker only starts with isRootless = false.";
    }
    {
      assertion = dropContainerLogs == [ ] || enableDocker;
      message = "services.monitoring.useAlloy: dropContainerLogs requires enableDocker.";
    }
    {
      assertion = lib.all (
        drop: lib.isAttrs drop && lib.isString (drop.container or null) && lib.isString (drop.expression or null)
      ) dropContainerLogs;
      message = "services.monitoring.useAlloy: every entry of dropContainerLogs needs a container and an expression.";
    }
  ];

  services.alloy = {
    enable = true;
    extraFlags = [ "--disable-reporting" ];
  };

  environment.etc = {
    "alloy/config.alloy".text = hostConfig;
    "alloy/docker.alloy" = lib.mkIf enableDocker { text = dockerConfig; };
    "alloy/smart.alloy" = lib.mkIf enableSmart { text = smartConfig; };
  };

  # A fixed user instead of the dynamic one of nixpkgs, so that the state (how far
  # each log was read) can be persisted under its own name.
  users.users.alloy = {
    isSystemUser = true;
    group = "alloy";
  };
  users.groups.alloy = { };

  systemd.services.alloy.serviceConfig = {
    DynamicUser = lib.mkForce false;
    User = "alloy";
    Group = "alloy";
    StateDirectoryMode = "0700";
    # What the dynamic user implied.
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectHome = "read-only";
    ProtectSystem = "strict";
    RemoveIPC = true;
    RestrictSUIDSGID = true;
  }
  // lib.optionalAttrs enableDocker {
    SupplementaryGroups = [ "docker" ];
    # The container metrics need files in /var/lib/docker that only root can read.
    # The Docker group already is as powerful as root.
    AmbientCapabilities = [ "CAP_DAC_READ_SEARCH" ];
    CapabilityBoundingSet = [ "CAP_DAC_READ_SEARCH" ];
  };

  services.prometheus.exporters.smartctl = lib.mkIf enableSmart {
    enable = true;
    listenAddress = "127.0.0.1";
  };

  environment.persistence.${path}.directories = [
    {
      directory = dataDir;
      user = "alloy";
      group = "alloy";
      mode = "0700";
    }
  ];
}
