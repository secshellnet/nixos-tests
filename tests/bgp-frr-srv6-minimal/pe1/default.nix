{
  imports = [
    ./cust-a-bgp.nix
    ./cust-b-ospf.nix
  ];
  virtualisation.interfaces = {
    eth2 = {
      vlan = 5;
      assignIP = false;
    };
    eth5 = {
      vlan = 6;
      assignIP = false;
    };
  };
  boot.kernelModules = [ "vrf" ]; # required for setting strict_mode, which may be applied before the first vrf has been created
  networking = {
    iproute2.enable = true;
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
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          eth2 = {
            link = {
              state = "up";
              kind = "physical";
            };
            sysctl.ipv6.seg6_enabled = 1;
          };
          eth5 = {
            link = {
              state = "up";
              kind = "physical";
            };
            sysctl.ipv6.seg6_enabled = 1;
          };
          loopback = {
            addresses = [ "2001:db8:1:ffff::1/128" ];
            link = {
              state = "up";
              kind = "dummy";
            };
          };
        };
        sysctl = {
          all = {
            ipv4.forwarding = 1;
            ipv6.forwarding = 1;
          };
          vrf.strict_mode = 1;
        };
        routing.rules = [
          {
            priority = 500;
            table = "main";
            from = "2001:db8:1:ffff::1";
            to = "2001:db8:2::/48";
          }
          {
            priority = 500;
            table = "main";
            from = "2001:db8:1:ffff::1";
            to = "2001:db8:3::/48";
          }
          {
            priority = 32765;
            table = "local";
          }
          {
            priority = 32765;
            table = "local";
            family = "inet6";
          }
        ];
      };
    };
  };
  services.frr = {
    bgpd.enable = true;
    ospfd.enable = true;
    ospf6d.enable = true;
    isisd.enable = true;
    config = ''
      ipv6 route 2001:db8:1::/48 blackhole

      interface eth2
        ipv6 router isis provider
      exit

      interface eth5
        ipv6 router isis provider
      exit

      interface loopback
        ipv6 router isis provider
      exit

      router bgp 65000
        bgp router-id 192.0.2.1
        no bgp ebgp-requires-policy
        no bgp default ipv4-unicast
        neighbor PE peer-group
        neighbor PE remote-as internal
        neighbor PE update-source loopback
        neighbor PE capability extended-nexthop
        neighbor 2001:db8:2:ffff::1 peer-group PE
        neighbor 2001:db8:2:ffff::1 description PE2
        neighbor 2001:db8:3:ffff::1 peer-group PE
        neighbor 2001:db8:3:ffff::1 description PE3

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
        net 49.0000.1920.0000.2001.00
        redistribute ipv6 static level-2
      exit

      segment-routing
        srv6
          locators
            locator L3VPN
              prefix 2001:db8:1:aaa::/64
              behavior usid
            exit
          exit
        exit
      exit
    '';
  };
}
