{
  virtualisation.interfaces.eth3 = {
    vlan = 31;
    assignIP = false;
  };
  systemd.network = {
    config.routeTables.B = 101;
    networks = {
      "12-B" = {
        matchConfig.Name = "B";
        linkConfig = {
          ActivationPolicy = "up";
          RequiredForOnline = "no";
        };
      };
      "13-eth3" = {
        matchConfig.Name = "eth3";
        address = [ "10.0.10.2/31" ];
        networkConfig.VRF = "B";
      };
    };
    netdevs."B" = {
      enable = true;
      netdevConfig = {
        Kind = "vrf";
        Name = "B";
      };
      vrfConfig.Table = 101;
    };
  };
  networking.firewall.extraCommands = ''
    iptables -I INPUT -p 89 -j ACCEPT
    ip6tables -I INPUT -p 89 -j ACCEPT

    ip6tables -A INPUT -p icmpv6 --icmpv6-type 130 -j ACCEPT # MLD Query
    ip6tables -A INPUT -p icmpv6 --icmpv6-type 131 -j ACCEPT # MLD Report
    ip6tables -A INPUT -p icmpv6 --icmpv6-type 132 -j ACCEPT # MLD Done
  '';
  boot.kernel.sysctl."net.ipv4.conf.B.rp_filter" = 0;
  services.frr = {
    ospfd.enable = true;
    ospf6d.enable = true;
    config = ''
      vrf B
      exit-vrf

      interface eth3
        ip ospf area 0
        ip ospf network point-to-point
        ipv6 ospf6 area 0
      exit

      router ospf vrf B
        ospf router-id 192.0.2.2
        redistribute bgp

      router ospf6 vrf B
        ospf6 router-id 192.0.2.2
        redistribute bgp

      router bgp 65000 vrf B
        bgp router-id 192.0.2.2
        no bgp default ipv4-unicast
        sid vpn per-vrf export 101

        address-family ipv4 unicast
          redistribute ospf
          ! redistribute transport network to ce
          redistribute connected
          rd vpn export 192.0.2.2:101
          rt vpn both 65000:101
          export vpn
          import vpn
        exit-address-family

        address-family ipv6 unicast
          redistribute ospf6
          rd vpn export 192.0.2.2:101
          rt vpn both 65000:101
          export vpn
          import vpn
        exit-address-family
      exit
    '';
  };
}
