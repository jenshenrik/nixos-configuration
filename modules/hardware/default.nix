{ ... }:

{
  imports = [
    ./nvidia.nix
    ./intel-gpu.nix
    ./zram-swap.nix
  ];
}
