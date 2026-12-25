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
# `voiceModelPath` turns speech on: the replies are synthesized here and
# streamed to the chat window. It is a folder that holds one folder per model
# (Style-Bert-VITS2, Qwen3-TTS, and alignment models); the chat window picks
# the backend and model. The models are personal data, so this is a path on the
# host and not part of the Nix store; a folder under /var/lib/toss-assistant is
# persisted with the rest of the state. `voiceInt8Bert` and `voiceLength` only
# apply to Style-Bert-VITS2.
#
# Chat history, memory, and the provider and voice chosen in the chat window
# live in /var/lib/toss-assistant, which is persisted. Camera frames are not
# stored.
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
  voiceModelPath ? null,
  voiceThreads ? 4,
  voiceInt8Bert ? true,
  voiceLength ? 1.0,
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
    {
      assertion = voiceModelPath == null || (lib.isString voiceModelPath && lib.hasPrefix "/" voiceModelPath);
      message = "services.useTossAssistant: voiceModelPath must be null or an absolute path.";
    }
    {
      assertion = voiceModelPath == null || enableChat;
      message = "services.useTossAssistant: voiceModelPath needs enableChat (the speech reads the chat replies).";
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
    voice = lib.mkIf (voiceModelPath != null) {
      enable = true;
      models = voiceModelPath;
      threads = voiceThreads;
      int8Bert = voiceInt8Bert;
      length = voiceLength;
    };
  };

  # systemd applies this mode to the directory at every start. The upstream unit
  # does not set it, and the default 0755 would undo the 0700 below.
  systemd.services.toss-assistant.serviceConfig.StateDirectoryMode = "0700";

  environment.persistence.${path}.directories = [
    {
      directory = "/var/lib/toss-assistant";
      user = username;
      group = config.users.users.${username}.group;
      mode = "0700";
    }
  ];
}
