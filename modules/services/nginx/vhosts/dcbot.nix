{
  path ? "/gal",
  port ? 28417,
}: import ./port-redirect-helper.nix {
  inherit path port;
  # The dashboard is built for this path (DCBOT_WEB_BASE) and only polls its api.
  proxyWebsockets = false;
  extraConfig = ''
    proxy_buffering off;
    proxy_read_timeout 120s;
    proxy_send_timeout 120s;
    client_max_body_size 1m;
  '';
}
