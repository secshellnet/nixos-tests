{
  imports = [
    ../pe.nix
    ./cust-a-bgp.nix
    ./cust-b-ospf.nix
    ./cust-c-static.nix
  ];
  virtualisation.interfaces = {
    eth1 = {
      vlan = 5;
      assignIP = false;
    };
    eth5 = {
      vlan = 7;
      assignIP = false;
    };
  };
  networking = {
    localCommands = ''
      # https://github.com/FRRouting/frr/issues/15909
      ip -4 rule del pref 0
      ip -6 rule del pref 0
    '';
    firewall = {
      allowedTCPPorts = [ 179 ];
      extraCommands = ''
        ip6tables -I INPUT -m pkttype --pkt-type unicast -j ACCEPT
        ip6tables -I INPUT -m pkttype --pkt-type multicast -j ACCEPT
      '';
    };
  };
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv6.conf.all.forwarding" = 1;
  };
  systemd.network = {
    enable = true;
    config.addRouteTablesToIPRoute2 = true;
    networks = {
      "4-lo" = {
        matchConfig.Name = "lo";
        address = [ "2001:db8:3:ffff::1/128" ];
        routingPolicyRules = [
          {
            Priority = 500;
            From = "2001:db8:3:ffff::1";
            To = "2001:db8:1::/48";
          }
          {
            Priority = 500;
            From = "2001:db8:3:ffff::1";
            To = "2001:db8:2::/48";
          }
          {
            Priority = 32765;
            Table = "local";
            Family = "ipv4";
          }
          {
            Priority = 32765;
            Table = "local";
            Family = "ipv6";
          }
        ];
      };
      "5-eth1".matchConfig.Name = "eth1";
      "6-eth5".matchConfig.Name = "eth5";
    };
  };
  boot.kernel.sysctl = {
    "net.ipv6.conf.eth1.seg6_enabled" = 1;
    "net.ipv6.conf.eth5.seg6_enabled" = 1;

    "net.vrf.strict_mode" = 1;
  };
  services.frr = {
    bgpd.enable = true;
    isisd.enable = true;
    config = ''
      ipv6 route 2001:db8:3::/48 blackhole

      interface eth1
        ipv6 router isis provider
      exit

      interface eth5
        ipv6 router isis provider
      exit

      interface lo
        ipv6 router isis provider
      exit

      router bgp 65000
        bgp router-id 192.0.2.3
        no bgp ebgp-requires-policy
        no bgp default ipv4-unicast
        neighbor PE peer-group
        neighbor PE remote-as internal
        neighbor PE update-source lo
        neighbor PE capability extended-nexthop
        neighbor 2001:db8:1:ffff::1 peer-group PE
        neighbor 2001:db8:1:ffff::1 description PE1
        neighbor 2001:db8:2:ffff::1 peer-group PE
        neighbor 2001:db8:2:ffff::1 description PE2

        segment-routing srv6
          locator L3VPN
        exit

        address-family ipv4 vpn
          neighbor PE activate
          neighbor PE next-hop-self
        exit-address-family

        address-family ipv6 vpn
          neighbor PE activate
          neighbor PE next-hop-self
        exit-address-family
      exit

      router isis provider
        is-type level-2-only
        net 49.0000.1920.0000.2003.00
        redistribute ipv6 static level-2
      exit

      segment-routing
        srv6
          locators
            locator L3VPN
              prefix 2001:db8:3:aaa::/64
              behavior usid
            exit
          exit
        exit
      exit
    '';
  };
}
