{
  virtualisation.interfaces.eth2 = {
    vlan = 30;
    assignIP = false;
  };
  networking = {
    iproute2.rttablesExtraConfig = ''
      100 A
    '';
    ifstate.settings.interfaces = {
      A = {
        link = {
          state = "up";
          kind = "vrf";
          vrf_table = 100;
        };
        sysctl.ipv4.rp_filter = 0; # not working
      };
      eth2.link = {
        state = "up";
        kind = "physical";
        master = "A";
      };
    };
  };
  boot.kernel.sysctl."net.ipv4.conf.A.rp_filter" = 0;
  services.frr.config = ''
    vrf A
    exit-vrf

    router bgp 65000 vrf A
      bgp router-id 192.0.2.2
      no bgp ebgp-requires-policy
      no bgp reject-as-sets
      no bgp default ipv4-unicast
      no bgp network import-check
      neighbor eth2 interface remote-as 65001
      no neighbor eth2 enforce-first-as
      no neighbor eth2 capability link-local
      sid vpn per-vrf export 100

      address-family ipv4 unicast
        neighbor eth2 activate
        neighbor eth2 soft-reconfiguration inbound
        rd vpn export 192.0.2.2:100
        rt vpn both 65000:100
        export vpn
        import vpn
      exit-address-family

      address-family ipv6 unicast
        neighbor eth2 activate
        neighbor eth2 soft-reconfiguration inbound
        rd vpn export 192.0.2.2:100
        rt vpn both 65000:100
        export vpn
        import vpn
      exit-address-family
    exit
  '';
}
