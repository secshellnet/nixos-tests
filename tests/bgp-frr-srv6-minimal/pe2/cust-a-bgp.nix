{
  virtualisation.interfaces.eth3 = {
    vlan = 21;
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
      eth3 = {
        addresses = [ "fe80::1" ];
        link = {
          state = "up";
          kind = "physical";
          master = "A";
        };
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
      no bgp default ipv4-unicast

      neighbor fe80::2 remote-as 65001
      neighbor fe80::2 capability extended-nexthop
      neighbor fe80::2 interface eth3
      sid vpn per-vrf export 100

      address-family ipv4 unicast
        neighbor fe80::2 activate
        neighbor fe80::2 soft-reconfiguration inbound
        rd vpn export 192.0.2.2:100
        rt vpn both 65000:100
        export vpn
        import vpn
      exit-address-family

      address-family ipv6 unicast
        neighbor fe80::2 activate
        neighbor fe80::2 soft-reconfiguration inbound
        rd vpn export 192.0.2.2:100
        rt vpn both 65000:100
        export vpn
        import vpn
      exit-address-family
    exit
  '';
}
