{
  config,
  lib,
  ...
}:
{
  # FRR SRv6 requires VRFs to use strict mode. The VRF kernel module may be
  # loaded implicitly when ifstate creates the first VRF interface, but that
  # can happen after the global net.vrf.strict_mode sysctl is applied. Load the
  # module early so the sysctl is available when it is applied.
  boot.kernelModules = [ "vrf" ];

  # ifstate configures per-interface rp_filter values, which IPv4 forwarding
  # requires. systemd-sysctl may overwrite those values with the default, so
  # this makes it ignore interfaces that have rp_filter configured in ifstate.
  environment.etc."sysctl.d/60-vrf.conf" = lib.mkIf (config.networking.ifstate.enable) {
    text = lib.concatMapStringsSep "\n" (name: "-net.ipv4.conf.${name}.rp_filter") (
      builtins.attrNames (
        lib.filterAttrs (
          _: iface: iface ? sysctl && iface.sysctl ? ipv4 && iface.sysctl.ipv4 ? rp_filter
        ) config.networking.ifstate.settings.interfaces
      )
    );
  };
}
