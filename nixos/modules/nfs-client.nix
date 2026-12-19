{ config, pkgs, hosts, username, ... }:
let
  nfsOpts = [ "rw" "_netdev" "x-systemd.automount" "noauto" "nofail" "vers=4" "x-systemd.mount-timeout=60s" ];
  server = "server.taila93a39.ts.net";
in
{
  fileSystems."/home/${username}/.vault" = {
    device = "${server}:/mnt/tank/files/rileyboughner/obsidian";
    fsType = "nfs";
    options = nfsOpts;
  };

  fileSystems."/home/${username}/Documents" = {
    device = "${server}:/mnt/tank/files/rileyboughner/Documents";
    fsType = "nfs";
    options = nfsOpts;
  };

  fileSystems."/home/${username}/Torrents" = {
    device = "${server}:/mnt/tank/media/torrents/manual";
    fsType = "nfs";
    options = nfsOpts;
  };

  environment.systemPackages = with pkgs; [
    nfs-utils
  ];
}
