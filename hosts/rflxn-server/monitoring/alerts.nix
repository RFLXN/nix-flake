# Alert rules of this host, for `alertRules` of `monitoring.useGrafana`.
{ lib }:
let
  # Containers that have to run. Update this when a Compose project in
  # ~/containers is added, renamed or retired.
  containers = [
    "d2-compendium-kr-cloudflared-1"
    "d2-compendium-kr-web-1"
    "dcbot-api-1"
    "dcbot-bot-1"
    "dcbot-web-1"
    "discordlfgbot-be-1"
    "discordlfgbot-discord-1"
    "muse"
    "xivmitm"
  ];

  # User services worth a message. Others come and go with development work.
  userServices = [
    "daily-check.service"
    "t3code.service"
  ];
in
[
  # Without its metrics, a rule would stay silent instead of firing.
  {
    name = "Metrics missing";
    # `absent` only keeps the label of a plain selector.
    expr = "up == bool 0 or " + lib.concatMapStringsSep " or " (job: ''absent(up{job="${job}"})'') [
      "host"
      "containers"
      "smart"
    ];
    for = "5m";
    summary = "No {{ $labels.job }} metrics for 5 minutes, so their alerts do not work";
  }

  # Host
  {
    name = "Disk almost full";
    expr = ''max by (device) (1 - node_filesystem_avail_bytes{fstype=~"btrfs|vfat"} / node_filesystem_size_bytes) > 0.85'';
    for = "10m";
    summary = "{{ $labels.device }} is {{ humanizePercentage $values.A.Value }} full";
  }
  {
    name = "Memory almost full";
    expr = "1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes > 0.9";
    for = "10m";
    summary = "{{ humanizePercentage $values.A.Value }} of the memory is in use";
  }
  # zram makes a full swap normal, so look at the time lost by waiting for memory.
  {
    name = "Memory pressure";
    expr = "rate(node_pressure_memory_stalled_seconds_total[10m]) > 0.1";
    for = "5m";
    summary = "Everything waited for memory {{ humanizePercentage $values.A.Value }} of the time";
  }
  {
    name = "Out of memory";
    expr = "increase(node_vmstat_oom_kill[15m]) > 0";
    summary = "The kernel killed a process because the memory ran out";
  }
  {
    name = "CPU too hot";
    expr = ''node_hwmon_temp_celsius * on (chip) group_left (chip_name) node_hwmon_chip_names{chip_name="k10temp"} > 90'';
    for = "5m";
    summary = "The CPU is at {{ humanize $values.A.Value }} °C";
  }
  # The link also goes up and down while the machine boots.
  {
    name = "Network link dropped";
    expr = ''increase(node_network_carrier_changes_total{device="enp5s0"}[10m]) > 0 and on (instance) time() - node_boot_time_seconds > 900'';
    summary = "The link of {{ $labels.device }} went down";
  }

  # Disks
  {
    name = "Disk failing";
    expr = "smartctl_device_smart_status == bool 0";
    summary = "SMART reports {{ $labels.device }} as failing";
  }
  {
    name = "Disk errors";
    expr = ''delta(smartctl_device_attribute{attribute_id=~"5|187|197|198",attribute_value_type="raw"}[1d]) > 0'';
    summary = "{{ $labels.attribute_name }} of {{ $labels.device }} went up";
  }
  # Both SSDs are Crucial BX500, which count this down from 100.
  {
    name = "SSD worn out";
    expr = ''100 - smartctl_device_attribute{attribute_name="Percent_Lifetime_Remain",attribute_value_type="value"} > 90'';
    summary = "{{ $labels.device }} has used {{ humanize $values.A.Value }}% of its rated life";
  }
  # These counters are kept on the disk. Reset them with `btrfs device stats -z`.
  {
    name = "Btrfs errors";
    expr = "sum by (device) (node_btrfs_device_errors_total) > 0";
    summary = "Btrfs counted {{ humanize $values.A.Value }} errors on {{ $labels.device }}";
  }

  # Containers
  {
    name = "Container not running";
    expr = lib.concatMapStringsSep " or " (
      name: ''absent(container_last_seen{name="${name}"})''
    ) containers;
    for = "5m";
    summary = "{{ $labels.name }} is not running";
  }
  {
    name = "Container unhealthy";
    expr = ''container_health_state{name!=""} == bool 0'';
    for = "3m";
    summary = "The health check of {{ $labels.name }} fails";
  }
  {
    name = "Container restarting";
    expr = ''changes(container_start_time_seconds{name!=""}[15m]) > 2'';
    summary = "{{ $labels.name }} started {{ humanize $values.A.Value }} times in 15 minutes";
  }

  # Logs. Grafana logs the queries of these rules, so a rule must not match its own text.
  {
    name = "Service failed";
    datasource = "loki";
    expr = ''sum by (unit) (count_over_time({job="journal", scope="system", unit=~".+"} | identifier="systemd" |= `Failed with result` [10m])) > 0'';
    summary = "{{ $labels.unit }} failed {{ humanize $values.A.Value }} times in 10 minutes";
  }
  {
    name = "User service failed";
    datasource = "loki";
    expr = ''sum by (unit) (count_over_time({job="journal", scope="user", unit=~"${lib.concatStringsSep "|" userServices}"} | identifier="systemd" |= `Failed with result` [10m])) > 0'';
    summary = "{{ $labels.unit }} failed {{ humanize $values.A.Value }} times in 10 minutes";
  }
  {
    name = "Disk errors in kernel log";
    datasource = "loki";
    expr = ''sum(count_over_time({job="journal", transport="kernel"} |~ `I/O error|checksum (error|verify failed)|ata[0-9.]+: failed command` [10m])) > 0'';
    summary = "The kernel logged {{ humanize $values.A.Value }} disk errors in 10 minutes";
  }
]
