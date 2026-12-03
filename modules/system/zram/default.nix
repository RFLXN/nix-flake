{ memoryPercent ? 25, priority ? 10 }:
{ ... }: {
  zramSwap = {
    enable = true;
    inherit memoryPercent priority;
  };
}
