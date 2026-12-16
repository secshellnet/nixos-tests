{
  virtualisation.interfaces.eth4 = {
    vlan = 32;
    assignIP = false;
  };
  systemd.network = {
    config.routeTables.C = 102;
    networks = {
      "14-C" = {
        matchConfig.Name = "C";
        linkConfig = {
          ActivationPolicy = "up";
          RequiredForOnline = "no";
        };
      };
      "15-eth4" = {
        matchConfig.Name = "eth4";
        address = [ "fe80::1/64" ];
        networkConfig.VRF = "C";
      };
    };
    netdevs."C" = {
      enable = true;
      netdevConfig = {
        Kind = "vrf";
        Name = "C";
      };
      vrfConfig.Table = 102;
    };
  };
  boot.kernel.sysctl."net.ipv4.conf.C.rp_filter" = 0;
  services.frr.config = ''
    vrf C
      ip route 10.0.0.6/32 fe80::2 eth4
      ipv6 route 2001:db8:60::/48 fe80::2 eth4
    exit-vrf

    router bgp 65000 vrf C
      bgp router-id 192.0.2.2
      no bgp default ipv4-unicast
      sid vpn per-vrf export 102

      address-family ipv4 unicast
        network 10.0.0.6/32
        rd vpn export 192.0.2.2:102
        rt vpn both 65000:102
        export vpn
        import vpn
      exit-address-family

      address-family ipv6 unicast
        network 2001:db8:60::/48
        rd vpn export 192.0.2.2:102
        rt vpn both 65000:102
        export vpn
        import vpn
      exit-address-family
    exit
  '';
}
