{ config, pkgs, lib, hosts, ... }:

{
  services.openssh.enable = true;
  # Key-only SSH (audit item 5, 2026-12-17). KbdInteractive must go too:
  # with PAM it would otherwise still accept passwords.
  services.openssh.settings.PasswordAuthentication = false;
  services.openssh.settings.KbdInteractiveAuthentication = false;
  programs.ssh = {
    extraConfig = ''

      Host server
        HostName ${hosts.server.ip}
        User ${hosts.server.user}
        IdentityFile /run/agenix/server-ssh-key

      Host desktop
        HostName ${hosts.desktop.ip}
        User ${hosts.desktop.user}
        IdentityFile /run/agenix/desktop-ssh-key

    '';
  };

  networking.firewall.allowedTCPPorts = [ 22 ];
}
