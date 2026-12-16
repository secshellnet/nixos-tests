{
  virtualisation.interfaces.eth2 = {
    vlan = 30;
    assignIP = false;
  };
  systemd.network = {
    config.routeTables.A = 100;
    networks = {
      "10-A" = {
        matchConfig.Name = "A";
        linkConfig = {
          ActivationPolicy = "up";
          RequiredForOnline = "no";
        };
      };
      "11-eth2" = {
        matchConfig.Name = "eth2";
        address = [ "fe80::1/64" ];
        networkConfig.VRF = "A";
      };
    };
    netdevs."A" = {
      enable = true;
      netdevConfig = {
        Kind = "vrf";
        Name = "A";
      };
      vrfConfig.Table = 100;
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
      neighbor fe80::2 interface eth2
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
