{ pkgs, ... }:

{
  # Nightly backup of /mnt/tank service state onto the separate physical
  # drive at /mnt/backup. The work lives in the platform repo script
  # (scope, excludes, pg_dumps, --delete with dated --backup-dir snapshots
  # pruned after 7 days — see the script header). This unit just runs it
  # as root at 03:00; root is required since /mnt/backup and most of
  # /mnt/tank/services are root-owned.
  #
  # Phase 1 expansion 2026-12-17: until this module is rebuilt, a systemd
  # user timer (03:30, ~/.platform/homelab/systemd-user/) runs the same
  # script via a throwaway root container. The script detects when this
  # system unit points at it and turns the user-timer run into a no-op,
  # so after rebuilding the user timer can be disabled at leisure.
  systemd.services.tank-backup = {
    description = "Backup tank service state to /mnt/backup (platform tank-backup.sh)";
    # Item 1 alerting glue: page ntfy if the system backup unit fails
    # (the script also self-pages; this covers unit-level failures).
    unitConfig.OnFailure = "tank-backup-failure-notify.service";
    path = with pkgs; [
      bash
      coreutils
      docker
      findutils
      gnugrep
      gzip
      kubectl
      rsync
      util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      Nice = 19;
      IOSchedulingClass = "idle";
      TimeoutStartSec = "4h";
      ExecStart = "/home/admin/.platform/homelab/scripts/tank-backup.sh";
    };
  };

  systemd.services.tank-backup-failure-notify = {
    description = "Publish ntfy alert when system tank-backup fails";
    serviceConfig = {
      Type = "oneshot";
      User = "admin";
      ExecStart = "/home/admin/.platform/homelab/scripts/ntfy-notify.sh 5 \"tank-backup FAILED\" \"tank-backup.service (system unit) failed on server. Check: systemctl status tank-backup.service\" rotating_light";
    };
  };

  systemd.timers.tank-backup = {
    description = "Daily timer for tank-backup.service";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:00";
      Persistent = true;
    };
  };
}
