inputs@{ config, pkgs, lib, ... }:
let
  standardUser = inputs.username;
in
{
  services.k3s = {
    enable = true;
    role = "server";


    extraFlags = toString [
      # 0640 root:kubectl, not 0644 world-readable cluster-admin
      # (audit item 5). admin is in kubectl; dashboard reads as root.
      "--write-kubeconfig-mode=0640"
      "--write-kubeconfig-group=kubectl"
    ];
  };

  environment.systemPackages = with pkgs; [ # These are essential programs
    kubernetes-helm
    fluxcd
  ];


  networking.firewall.allowedTCPPorts = [
    6443
  ];

}

