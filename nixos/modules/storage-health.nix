{ pkgs, lib, ... }:

let
  # smartd -M exec target: publish to the item-1 ntfy topic. Runs as root
  # (smartd), reads the publisher token file (admin-owned, 600) at runtime;
  # the token value is never in the Nix store or this repo.
  smartdNtfy = pkgs.writeShellScript "smartd-ntfy" ''
    set -u
    token_file=/home/admin/.config/server-alerts/ntfy-scripts.token
    [ -r "$token_file" ] || exit 0
    token=$(cat "$token_file")
    prio=5
    [ "''${SMARTD_FAILTYPE:-}" = "test" ] && prio=3
    ${pkgs.curl}/bin/curl -fsS --max-time 10 \
      -H "Authorization: Bearer $token" \
      -H "Title: ''${SMARTD_SUBJECT:-SMART alert on server}" \
      -H "Priority: $prio" \
      -H "Tags: warning" \
      --data-binary "''${SMARTD_FULLMESSAGE:-SMART problem on ''${SMARTD_DEVICE:-unknown device}}" \
      http://127.0.0.1:8083/server-alerts >/dev/null
  '';
in
{
  # Item 3 (2026-12-17 platform audit): SMART monitoring + btrfs scrub.
  # First SMART read that day (privileged container): all 4 drives PASSED,
  # 0 reallocated / pending / uncorrectable. smartd keeps it that way
  # visibly: daily short self-test 04:00, weekly long Sunday 04:00,
  # failures page ntfy server-alerts (item 1).
  services.smartd = {
    enable = true;
    autodetect = false; # explicit list only; sde is a USB gadget, not a disk
    notifications = {
      mail.enable = false;
      wall.enable = false;
      x11.enable = false;
    };
    defaults.monitored =
      "-a -o on -S on -W 0,50,60 -s (S/../.././04|L/../../7/04) "
      + "-m <nomailer> -M exec ${smartdNtfy}";
    devices = [
      { device = "/dev/disk/by-id/ata-ST12000VN0007-2GS116_ZJV1ESHB"; } # tank sda
      { device = "/dev/disk/by-id/ata-ST12000VN0007-2GS116_ZJV4V1L0"; } # tank sdc
      { device = "/dev/disk/by-id/ata-HGST_HTS541075A9E680_JD130E1BGZBDWM"; } # backup sdb
      { device = "/dev/disk/by-id/ata-MTFDDAK512MAY-1AE1ZABHA_14160C15B106"; } # root SSD sdd
    ];
  };

  # Ad-hoc smartctl for humans; /dev/sd* is root:disk 660, so unprivileged
  # reads still need the privileged-container path or smartd's logs.
  environment.systemPackages = [ pkgs.smartmontools ];

  # Monthly scrub, 1st 00:30, idle IO priority (module default). The
  # item-1 exporter reads `btrfs scrub status`, so the scrub-age alert
  # arms itself once the first scrub finishes.
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/mnt/tank" "/mnt/backup" ];
    interval = "*-*-01 00:30:00";
  };
  # Module default AccuracySec=1d would let the scrub start any time that
  # day; pin it near 00:30 instead.
  systemd.timers."btrfs-scrub@".timerConfig.AccuracySec = lib.mkForce "15min";

  # One-shot first scrub (tank never scrubbed before 2026-12-17):
  # 2026-12-18 00:30, best-effort lowest IO priority so it finishes in
  # roughly a day instead of starving at idle class. Remove this block
  # after it has run; monthly autoScrub above takes over.
  systemd.services.first-btrfs-scrub = {
    description = "First btrfs scrub of tank + backup (audit item 3, one-shot)";
    unitConfig.RequiresMountsFor = [ "/mnt/tank" "/mnt/backup" ];
    serviceConfig = {
      Type = "oneshot";
      Nice = 19;
      TimeoutStartSec = "3d";
      ExecStart = pkgs.writeShellScript "first-btrfs-scrub" ''
        set -u
        ${pkgs.btrfs-progs}/bin/btrfs scrub start -B -c 2 -n 7 /mnt/tank
        tank_rc=$?
        ${pkgs.btrfs-progs}/bin/btrfs scrub start -B -c 2 -n 7 /mnt/backup
        backup_rc=$?
        echo "first scrub done: tank rc=$tank_rc backup rc=$backup_rc"
        [ "$tank_rc" -eq 0 ] && [ "$backup_rc" -eq 0 ]
      '';
    };
  };
  systemd.timers.first-btrfs-scrub = {
    description = "One-shot first btrfs scrub 2026-12-18 00:30";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "2026-12-18 00:30:00";
      Persistent = true;
      AccuracySec = "1min";
    };
  };
}
