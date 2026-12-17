{ config, pkgs, ...}: 

{
  imports =
    [ # Include the results of the hardware scan.
      ../../configuration.nix
      ../../modules/nvidia.nix
      ../../modules/docker.nix
      ../../modules/kubernetes.nix
      ../../modules/nfs-server.nix
      ../../modules/samba-server.nix
      ../../modules/tank-backup.nix
      ../../modules/storage-health.nix
      ../../modules/tailscale.nix
      ../../modules/launcher-services.nix
      ../../modules/quickemu.nix
      # ../../modules/vm-cyber-defence.nix  # temporarily disabled to free RAM for windows-11 install
      ../../modules/vm-windows-11.nix
    ];

  networking.hostName = "server";
  # Data volume: 2-disk BTRFS RAID ("tank"). Never declared here, so the
  # 2026-11-09 crash left it unmounted and every service broke (530s).
  # nofail: a failed mount must not drop the boot into emergency mode.
  # mount-timeout=5min: after an unclean shutdown, open_ctree on this 11T
  # volume can take longer than systemd's default mount timeout, which
  # previously killed the mount mid-recovery and caused the emergency boot.
  fileSystems."/mnt/tank" = {
    device = "/dev/disk/by-label/tank";
    fsType = "btrfs";
    options = [ "nofail" "x-systemd.mount-timeout=5min" ];
  };

  # Tank-mount guard: docker/k3s must not start against an unmounted
  # /mnt/tank (2026-12-07 incident: containers came up on empty dirs).
  # Was running but undeclared; declared 2026-12-17 preflight.
  systemd.services.docker.unitConfig.RequiresMountsFor = "/mnt/tank";
  systemd.services.k3s.unitConfig.RequiresMountsFor = "/mnt/tank";
  fileSystems."/mnt/backup" = {
    device = "/dev/disk/by-label/backup";
    fsType = "btrfs";
    options = [ "nofail" ];
  };

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # -- ports --
  boot.kernel.sysctl."net.ipv4.ip_forward" = true;

  # Open necessary ports (already correct)
  networking.firewall.allowedTCPPorts = [ 80 443 5930 5931 ];
  # node-exporter (k8s hostNetwork) listens on the LAN IP :9100
  # unauthenticated. Prometheus scrapes from the pod CIDR and the
  # exporter checks from localhost; drop LAN/tailnet sources
  # (audit item 5). cloudflared metrics are bound to 127.0.0.1 in
  # its own config instead.
  networking.firewall.extraCommands = ''
    iptables -I INPUT 1 -p tcp --dport 9100 -s 192.168.1.0/24 -j DROP
    iptables -I INPUT 1 -p tcp --dport 9100 -s 100.64.0.0/10 -j DROP
    # ...but kubelet probes come from the host's own LAN IP; exempt it
    # (inserted last at position 1, so it matches before the DROPs).
    iptables -I INPUT 1 -p tcp --dport 9100 -s 192.168.1.2/32 -j ACCEPT
    iptables -I INPUT 1 -p tcp --dport 9100 -s 100.124.77.118/32 -j ACCEPT
  '';
  networking.firewall.extraStopCommands = ''
    iptables -D INPUT -p tcp --dport 9100 -s 192.168.1.0/24 -j DROP || true
    iptables -D INPUT -p tcp --dport 9100 -s 100.64.0.0/10 -j DROP || true
    iptables -D INPUT -p tcp --dport 9100 -s 192.168.1.2/32 -j ACCEPT || true
    iptables -D INPUT -p tcp --dport 9100 -s 100.124.77.118/32 -j ACCEPT || true
  '';
  networking.firewall.allowedUDPPorts = [ 51820 ];

  # Add NAT and forwarding rules for WireGuard
  #networking.firewall.extraCommands = ''
  #  iptables -A FORWARD -i wg0 -o eth0 -j ACCEPT
  #  iptables -A FORWARD -i eth0 -o wg0 -m state --state RELATED,ESTABLISHED -j ACCEPT
  #  iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
  #'';

  # packages
  environment.systemPackages = with pkgs; [
    btrfs-progs
  ];

  environment.sessionVariables = {
    MEDIA_DIRECTORY = "/mnt/tank/media";
    SERVICE_DIRECTORY = "/mnt/tank/services";
  };
  
}
