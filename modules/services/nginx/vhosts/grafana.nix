{
  path ? "/monitor",
  port ? 3000,
}: import ./port-redirect-helper.nix {
  # Has to be the `basePath` of `monitoring.useGrafana`.
  inherit path port;
}
