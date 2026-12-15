# toss-assistant: the server side of the TOSS deck's assistant. The deck sends
# its front camera frames here and gets face positions back; with `enableChat`
# the deck and the toss-connector web console also talk to an LLM through it.
#
# The service runs as the primary user, so the chat providers use that user's
# existing logins: Claude Code (`~/.claude`, needs `programs.useClaudeCode`)
# and, with `enableAgy`, the Antigravity CLI (needs `programs.useAntigravity`,
# which puts `agy` in the system path).
#
# `tokenFile` holds the shared token (one line, the same value as `token` in
# the deck's assistant.json). It is read through systemd LoadCredential and
# never copied to the Nix store.
#
# Clients are only checked against that token and the connection is plain
# `ws://`, so keep the port inside a trusted network.
#
# Chat history, memory, and the provider chosen from the chat window live in
# /var/lib/toss-assistant, which is persisted. Camera frames are not stored.
{
  tokenFile,
  host ? "0.0.0.0",
  port ? 7881,
  openFirewall ? false,
  enableChat ? true,
  enableClaudeCode ? true,
  enableAgy ? false,
  defaultProvider ? "claude-code",
  defaultModel ? null,
  defaultEffort ? "low",
  persistPath ? null,
}:
{ config, lib, username, defaultPersistPath, toss-connector, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
in
{
  imports = [ toss-connector.nixosModules.toss-assistant ];

  assertions = [
    {
      assertion = lib.isString tokenFile && lib.hasPrefix "/" tokenFile;
      message = "services.useTossAssistant: tokenFile must be an absolute path.";
    }
  ];

  services.toss-assistant = {
    enable = true;
    inherit tokenFile host port openFirewall;
    user = username;
    chat = {
      enable = enableChat;
      claudeCode.enable = enableClaudeCode;
      agy.enable = enableAgy;
      default = {
        provider = defaultProvider;
        model = defaultModel;
        effort = defaultEffort;
      };
    };
  };

  environment.persistence.${path}.directories = [
    {
      directory = "/var/lib/toss-assistant";
      user = username;
      group = config.users.users.${username}.group;
      mode = "0700";
    }
  ];
}
