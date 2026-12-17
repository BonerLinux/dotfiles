# Tailscale mesh VPN. Declared 2026-12-17 after preflight found the
# running server had tailscaled (since 2026-12-07) with no declaration
# in dotfiles, so any switch would have removed it and severed remote
# access. Plain node: no subnet routes, no exit node, no Tailscale SSH.
# Operator is admin so tailscale status works without sudo. State in
# /var/lib/tailscale persists across switches.
{ username, ... }:
{
  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--operator=${username}" ];
  };
}
