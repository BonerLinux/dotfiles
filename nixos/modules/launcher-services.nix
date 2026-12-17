# Launcher token server + theme-sync hub. Redeclared 2026-12-17: both
# units were running (since 2026-12-07) with no declaration in dotfiles,
# so any switch would have removed them. Sources recovered verbatim
# from the running store binaries into scripts/launcher-tokens and
# scripts/theme-sync. Both bind LAN + tailnet addresses only.
{ pkgs, username, hosts, ... }:
let
  tokenServer = pkgs.writeScriptBin "launcher-token-server"
    (builtins.readFile ../../scripts/launcher-tokens/token-server.py);
  themeSyncHub = pkgs.writeScriptBin "theme-sync-hub"
    (builtins.readFile ../../scripts/theme-sync/hub.py);
  bindHosts = "${hosts.server.ip},${hosts.server.tailnetIp}";
in
{
  systemd.services.launcher-token-server = {
    description = "Launcher token server";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.python3 ];
    environment = {
      TOKEN_SECRETS_DIR = "/home/${username}/.launcher-secrets";
      TOKEN_SERVER_HOSTS = bindHosts;
      TOKEN_SERVER_PORT = "8766";
    };
    serviceConfig = {
      ExecStart = "${tokenServer}/bin/launcher-token-server";
      Restart = "on-failure";
      RestartSec = 5;
      User = username;
    };
  };

  systemd.services.theme-sync-hub = {
    description = "Theme/wallpaper sync hub";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.python3 ];
    environment = {
      THEME_SYNC_HOSTS = bindHosts;
      THEME_SYNC_PORT = "8765";
      THEME_SYNC_STATE_DIR = "/var/lib/theme-sync";
    };
    serviceConfig = {
      ExecStart = "${themeSyncHub}/bin/theme-sync-hub";
      Restart = "on-failure";
      RestartSec = 5;
      DynamicUser = true;
      StateDirectory = "theme-sync";
    };
  };
}
