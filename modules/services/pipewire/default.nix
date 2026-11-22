{
  usePipewire = { }:
    { config, pkgs, ... }: {
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
        pulse.enable = true;
      };

      # services.pipewire.jack.enable is deprecated: it puts PipeWire's JACK
      # libraries on the global LD_LIBRARY_PATH. Install the pw-jack wrapper
      # instead, so JACK programs can be started as `pw-jack <program>`.
      environment.systemPackages = [ config.services.pipewire.package.jack ];
    };

  useDenoisedMic = import ./denoised-mic.nix;
  useLowLatency = import ./low-latency.nix;
  useAudioModes = import ./audio-modes.nix;
}
