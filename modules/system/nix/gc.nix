{ dates, options ? "--delete-older-than 30d" }:
{ ... }: {
  nix.gc = {
    automatic = true;
    inherit dates options;
    # A run missed while the machine was off starts at the next boot. Spread it
    # over the first minutes, so that it rarely competes with the boot and even a
    # short session gets to it.
    randomizedDelaySec = "10min";
  };
}
