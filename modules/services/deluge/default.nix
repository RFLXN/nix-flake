{
  authFile ? null,
  downloadDir ? null,
  incompleteDir ? null,
  webAuthFile ? null,
  webHost ? "0.0.0.0",
  webPort ? 8112,
  allowRemote ? false,
  persistPath ? null
}:
{
  config,
  lib,
  pkgs,
  defaultPersistPath,
  username,
  ...
}:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
  dataDir = "/var/lib/deluge";
  configDir = "${dataDir}/.config/deluge";
  primaryGroup = config.users.users.${username}.group;

  finishedDir = if downloadDir != null then downloadDir else "/home/${username}/data/torrents";
  effectiveDownloadDir = if incompleteDir != null then incompleteDir else finishedDir;

  baseConfig = lib.optionalAttrs (incompleteDir != null) {
    move_completed = true;
    move_completed_path = finishedDir;
  } // {
    allow_remote = allowRemote;
    # No port mappings on the router. Peers on the internet cannot connect to
    # Deluge then, only the other way around.
    upnp = false;
    natpmp = false;
    download_location = effectiveDownloadDir;
  };

  managedCoreConf = pkgs.writeText "core.conf" (builtins.toJSON baseConfig);

  coreutils = "${pkgs.coreutils}/bin";
  jq = "${pkgs.jq}/bin/jq";
  installDir = "${coreutils}/install -d -m 0770 -o ${username} -g ${primaryGroup}";
  installSecret = "${coreutils}/install -m 0600 -o ${username} -g ${primaryGroup}";

  # Sets the keys of the JSON object in file $1 in the Deluge config file $2
  # and keeps its other settings. A Deluge config file holds two JSON objects,
  # the file version and the settings, or only the settings. Deluge does not
  # write it atomically, so after a crash its backup may be the only good copy.
  mergeConfig = pkgs.writeShellScript "deluge-merge-config" ''
    set -eu
    umask 077
    managed=$1
    conf=$2

    for source in "$conf" "$conf.bak" "$managed"; do
      if ${jq} --exit-status --slurp \
        '(length == 1 or length == 2) and all(type == "object")' "$source" > /dev/null
      then
        break
      fi
    done
    if [ "$source" != "$conf" ]; then
      echo "$conf is missing or damaged, starting from $source"
    fi

    ${jq} --indent 4 --slurp --slurpfile managed "$managed" \
      '.[:-1] + [.[-1] + $managed[0]] | .[]' "$source" > "$conf.tmp"
    ${coreutils}/chown ${username}:${primaryGroup} "$conf.tmp"
    ${coreutils}/mv -f "$conf.tmp" "$conf"
  '';

  # Both scripts run as root ("+" prefix) because the secret files are not
  # readable by the service user.
  delugedConfig = pkgs.writeShellScript "deluged-config" ''
    set -eu
    ${installDir} ${lib.escapeShellArg configDir}
    ${mergeConfig} ${managedCoreConf} ${lib.escapeShellArg "${configDir}/core.conf"}
    ${lib.optionalString (authFile != null) ''
      ${installSecret} ${lib.escapeShellArg authFile} ${lib.escapeShellArg "${configDir}/auth"}
    ''}
  '';

  delugewebConfig = pkgs.writeShellScript "delugeweb-config" ''
    set -eu
    umask 077

    ${installDir} ${lib.escapeShellArg configDir}

    managed=$(${coreutils}/mktemp)
    trap '${coreutils}/rm -f "$managed"' EXIT

    ${jq} \
      --arg web_host ${lib.escapeShellArg webHost} \
      --argjson port ${toString webPort} \
      '{
        pwd_salt: (.pwd_salt // error("pwd_salt is missing")),
        pwd_sha1: (.pwd_sha1 // error("pwd_sha1 is missing")),
        port: $port,
        interface: $web_host
      }' ${lib.escapeShellArg webAuthFile} > "$managed"

    ${mergeConfig} "$managed" ${lib.escapeShellArg "${configDir}/web.conf"}
  '';
in
{
  assertions = [
    {
      assertion = webAuthFile != null || webHost == "0.0.0.0";
      message = "useDeluge: webHost is written to web.conf together with the web password, so it requires webAuthFile.";
    }
  ];

  services.deluge = {
    enable = true;
    user = username;
    group = primaryGroup;
    inherit dataDir;
    declarative = false;
    openFirewall = false;
    # Not applied by the non-declarative service itself; nixpkgs still uses it
    # to create the download directory. core.conf is updated below.
    config = baseConfig;
    web = {
      enable = true;
      port = webPort;
      openFirewall = false;
    };
  };

  systemd.services.deluged.serviceConfig.ExecStartPre = lib.mkBefore [ "+${delugedConfig}" ];

  systemd.services.delugeweb.serviceConfig.ExecStartPre = lib.mkIf (webAuthFile != null) (
    lib.mkBefore [ "+${delugewebConfig}" ]
  );

  environment.persistence.${path}.directories = [ dataDir ];
}
