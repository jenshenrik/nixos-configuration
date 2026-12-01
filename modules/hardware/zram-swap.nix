{
  nixos.modules.zram-swap = {
    # Give memory spikes room to recover without swapping to disk.
    zramSwap = {
      enable = true;
      memoryPercent = 50;
    };
  };
}
