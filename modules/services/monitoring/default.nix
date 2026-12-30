{
  useAlloy = import ./alloy.nix;
  useGrafana = import ./grafana.nix;
  useLoki = import ./loki.nix;
  usePrometheus = import ./prometheus.nix;
}
