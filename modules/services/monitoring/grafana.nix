# Grafana: shows the metrics of `usePrometheus` and the logs of `useLoki`, and
# sends alerts about them. Data sources, dashboards and alert rules come from
# this configuration and cannot be changed in the web interface; dashboards made
# there are kept in /var/lib/grafana.
#
# It only listens on 127.0.0.1. `nginx.vhosts.useGrafana` publishes it under a path,
# which `basePath` has to name too, because Grafana puts it into its links.
#
# `adminPasswordFile` is the password of the user `admin`. It is only read when
# the database is created; change it in the web interface afterwards.
# `secretKeyFile` is a random string that encrypts the secrets in the database.
# The files are read through systemd LoadCredential, so root can own them.
#
# `alertRules` is a list of:
#   name        shown in the message, must be unique
#   expr        PromQL or LogQL; the rule fires for every series it returns with
#               a value above 0, so compare with `== bool 0` to find zeros
#   summary     the message, a template: {{ $labels.name }}, {{ $values.A.Value }}
#   datasource  "prometheus" (default) or "loki"
#   for         how long it has to last before the rule fires, "0s" by default
#
# `discordWebhookFile` holds the URL of a Discord webhook (one line) that receives
# the alerts. Without it, they are only listed in the web interface.
{
  adminPasswordFile,
  secretKeyFile,
  discordWebhookFile ? null,
  # A directory of dashboards as JSON, as exported from the web interface.
  dashboards ? null,
  # The dashboard file to open with, instead of Grafana's own start page.
  homeDashboard ? null,
  alertRules ? [ ],
  prometheusUrl ? "http://127.0.0.1:9090",
  lokiUrl ? "http://127.0.0.1:3100",
  port ? 3000,
  basePath ? "/",
  persistPath ? null,
}:
{ config, lib, pkgs, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
  inherit (config.services.grafana) dataDir;

  credentials = {
    admin-password = adminPasswordFile;
    secret-key = secretKeyFile;
  }
  // lib.optionalAttrs (discordWebhookFile != null) {
    discord-webhook = discordWebhookFile;
  };
  credential = name: "$__file{/run/credentials/grafana.service/${name}}";

  localUrl = "http://127.0.0.1:${toString port}";

  ruleNames = map (rule: rule.name) alertRules;

  mkRule =
    {
      name,
      expr,
      summary,
      datasource ? "prometheus",
      for ? "0s",
    }:
    {
      uid = lib.toLower (lib.replaceStrings [ " " ] [ "-" ] name);
      title = name;
      inherit for;
      # There are no values when the query returned nothing or failed. Only a
      # failure sends a message then.
      annotations.summary = "{{ if $values.A }}${summary}{{ else }}the rule \"${name}\" could not be evaluated{{ end }}";
      condition = "B";
      # Most rules return nothing while all is well. A data source that does not
      # answer is an error instead, and that does send an alert.
      noDataState = "OK";
      execErrState = "Error";
      data = [
        {
          refId = "A";
          datasourceUid = datasource;
          relativeTimeRange = {
            from = 600;
            to = 0;
          };
          model = {
            refId = "A";
            inherit expr;
            instant = true;
            range = false;
            queryType = "instant";
          };
        }
        {
          refId = "B";
          datasourceUid = "__expr__";
          model = {
            refId = "B";
            type = "threshold";
            expression = "A";
            conditions = [
              {
                evaluator = {
                  type = "gt";
                  params = [ 0 ];
                };
              }
            ];
          };
        }
      ];
    };
in
{
  assertions = [
    {
      assertion = lib.all (file: lib.isString file && lib.hasPrefix "/" file) (lib.attrValues credentials);
      message = "services.monitoring.useGrafana: adminPasswordFile, secretKeyFile and discordWebhookFile must be absolute paths.";
    }
    {
      assertion = lib.allUnique ruleNames && lib.all (name: builtins.match "[A-Za-z0-9 -]{1,40}" name != null) ruleNames;
      message = "services.monitoring.useGrafana: the names of alertRules must be unique, at most 40 characters long, and made of letters, digits, spaces and hyphens.";
    }
    {
      assertion = lib.hasPrefix "/" basePath;
      message = "services.monitoring.useGrafana: basePath must start with a slash.";
    }
  ];

  services.grafana = {
    enable = true;

    # Grafana would otherwise download these on its first start.
    declarativePlugins = with pkgs.grafanaPlugins; [
      grafana-lokiexplore-app
      grafana-metricsdrilldown-app
      loki
      prometheus
    ];

    settings = {
      server = {
        http_addr = "127.0.0.1";
        http_port = port;
        # The proxy takes the path off again, so Grafana only needs it for its links.
        root_url = if basePath == "/" then "${localUrl}/" else "http://${config.networking.hostName}${lib.removeSuffix "/" basePath}/";
      };
      security = {
        admin_password = credential "admin-password";
        secret_key = credential "secret-key";
        disable_gravatar = true;
      };
      analytics = {
        reporting_enabled = false;
        check_for_updates = false;
        check_for_plugin_updates = false;
      };
      news.news_feed_enabled = false;
      # It logs every query otherwise, also those of the alert rules each minute.
      log.level = "warn";
      dashboards = lib.optionalAttrs (homeDashboard != null) {
        default_home_dashboard_path = "${homeDashboard}";
      };
    };

    provision = {
      enable = true;

      datasources.settings = {
        prune = true;
        datasources = [
          {
            name = "Prometheus";
            uid = "prometheus";
            type = "prometheus";
            url = prometheusUrl;
            isDefault = true;
            # The interval at which `useAlloy` collects.
            jsonData.timeInterval = "30s";
          }
          {
            name = "Loki";
            uid = "loki";
            type = "loki";
            url = lokiUrl;
          }
        ];
      };

      dashboards.settings.providers = lib.optional (dashboards != null) {
        name = "nix";
        options.path = dashboards;
      };

      alerting = {
        rules.settings.groups = lib.optional (alertRules != [ ]) {
          name = "nix";
          folder = "Alerts";
          interval = "1m";
          rules = map mkRule alertRules;
        };

        contactPoints.settings.contactPoints = lib.optional (discordWebhookFile != null) {
          name = "Discord";
          receivers = [
            {
              uid = "discord";
              type = "discord";
              settings = {
                url = credential "discord-webhook";
                title = config.networking.hostName;
                message = ''
                  {{ range .Alerts.Firing }}🔴 **{{ .Labels.alertname }}**: {{ .Annotations.summary }}
                  {{ end }}{{ range .Alerts.Resolved }}🟢 **{{ .Labels.alertname }}** resolved: {{ .Annotations.summary }}
                  {{ end }}'';
              };
            }
          ];
        };

        policies.settings.policies = lib.optional (discordWebhookFile != null) {
          receiver = "Discord";
          group_by = [ "alertname" ];
          group_wait = "30s";
          group_interval = "5m";
          repeat_interval = "1d";
        };
      };
    };
  };

  systemd.services.grafana.serviceConfig.LoadCredential = lib.mapAttrsToList (
    name: file: "${name}:${file}"
  ) credentials;

  environment.persistence.${path}.directories = [
    {
      directory = dataDir;
      user = "grafana";
      group = "grafana";
      mode = "0700";
    }
  ];
}
