{ lib, pkgs, ... }:
{
  virtualisation = {
    interfaces = {
      eth1 = {
        vlan = 10;
        assignIP = false;
      };
      eth2 = {
        vlan = 20;
        assignIP = false;
      };
      eth3 = {
        vlan = 11;
        assignIP = false;
      };
      eth4 = {
        vlan = 12;
        assignIP = false;
      };
    };
  };
  networking = {
    iproute2 = {
      enable = true;
      rttablesExtraConfig = ''
        100 A
        101 B
        102 C
      '';
    };
    localCommands = ''
      # https://github.com/FRRouting/frr/issues/15909
      ip -4 rule del pref 0
      ip -6 rule del pref 0
    '';
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          A = {
            link = {
              state = "up";
              kind = "vrf";
              vrf_table = 100;
            };
            sysctl.ipv4.rp_filter = 0; # not working
          };
          B = {
            link = {
              state = "up";
              kind = "vrf";
              vrf_table = 101;
            };
            sysctl.ipv4.rp_filter = 0; # not working
          };
          C = {
            link = {
              state = "up";
              kind = "vrf";
              vrf_table = 102;
            };
            sysctl.ipv4.rp_filter = 0; # not working
          };
          eth2 = {
            link = {
              state = "up";
              kind = "physical";
            };
            sysctl.ipv6.seg6_enabled = 1;
          };
          eth1.link = {
            state = "up";
            kind = "physical";
            master = "A";
          };
          eth3 = {
            addresses = [ "10.0.10.0/31" ];
            link = {
              state = "up";
              kind = "physical";
              master = "B";
            };
          };
          eth4 = {
            addresses = [ "fe80::1/64" ];
            link = {
              state = "up";
              kind = "physical";
              master = "C";
            };
          };
          loopback = {
            addresses = [ "2001:db8:1:ffff::1/128" ];
            link = {
              state = "up";
              kind = "dummy";
            };
          };
        };
        sysctl.all = {
          ipv4.forwarding = 1;
          ipv6.forwarding = 1;
        };
        routing.rules = [
          {
            priority = 500;
            table = "main";
            from = "2001:db8:1:ffff::1";
            to = "2001:db8:2::/48";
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
  boot.kernel.sysctl = {
    "net.ipv4.conf.A.rp_filter" = 0;
    "net.ipv4.conf.B.rp_filter" = 0;
    "net.ipv4.conf.C.rp_filter" = 0;
    "net.vrf.strict_mode" = 1; # not working
  };
  systemd.services.frr.preStart = ''
    ${lib.getExe' pkgs.busybox "sysctl"} -w net.vrf.strict_mode=1
  '';
  services.frr = {
    bgpd.enable = true;
    ospfd.enable = true;
    ospf6d.enable = true;
    isisd.enable = true;
    config = ''
      ipv6 route 2001:db8:1::/48 blackhole

      vrf A
      exit-vrf

      vrf B
      exit-vrf

      vrf C
        ip route 10.0.0.5/32 fe80::2 eth4
        ipv6 route 2001:db8:50::/48 fe80::2 eth4
      exit-vrf

      interface eth2
        ipv6 router isis provider
      exit

      interface loopback
        ipv6 router isis provider
      exit

      interface eth3
        ip ospf area 0
        ipv6 ospf6 area 0
      exit

      router bgp 65000
        bgp router-id 10.0.0.1
        no bgp ebgp-requires-policy
        no bgp reject-as-sets
        no bgp default ipv4-unicast
        no bgp network import-check
        neighbor PE peer-group
        neighbor PE remote-as internal
        no neighbor PE enforce-first-as
        neighbor PE update-source loopback
        neighbor PE capability extended-nexthop
        neighbor 2001:db8:2:ffff::1 peer-group PE
        neighbor 2001:db8:2:ffff::1 description PE2
        no neighbor 2001:db8:2:ffff::1 enforce-first-as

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

      router bgp 65000 vrf A
        bgp router-id 192.0.2.1
        no bgp ebgp-requires-policy
        no bgp reject-as-sets
        no bgp default ipv4-unicast
        no bgp network import-check
        neighbor eth1 interface remote-as 65001
        no neighbor eth1 enforce-first-as
        no neighbor eth1 capability link-local
        sid vpn per-vrf export 100

        address-family ipv4 unicast
          neighbor eth1 activate
          neighbor eth1 soft-reconfiguration inbound
          rd vpn export 192.0.2.1:100
          rt vpn both 65000:100
          export vpn
          import vpn
        exit-address-family

        address-family ipv6 unicast
          neighbor eth1 activate
          neighbor eth1 soft-reconfiguration inbound
          rd vpn export 192.0.2.1:100
          rt vpn both 65000:100
          export vpn
          import vpn
        exit-address-family
      exit

      router ospf vrf B
        ospf router-id 192.0.2.1
        redistribute bgp

      router ospf6 vrf B
        ospf6 router-id 192.0.2.1
        redistribute bgp

      router bgp 65000 vrf B
        bgp router-id 192.0.2.1
        no bgp default ipv4-unicast
        no bgp network import-check
        sid vpn per-vrf export 101

        address-family ipv4 unicast
          redistribute ospf
          ! redistribute transport network to ce
          redistribute connected
          rd vpn export 192.0.2.1:101
          rt vpn both 65000:101
          export vpn
          import vpn
        exit-address-family

        address-family ipv6 unicast
          redistribute ospf6
          rd vpn export 192.0.2.1:101
          rt vpn both 65000:101
          export vpn
          import vpn
        exit-address-family
      exit

      router bgp 65000 vrf C
        bgp router-id 192.0.2.1
        no bgp default ipv4-unicast
        no bgp network import-check
        sid vpn per-vrf export 102

        address-family ipv4 unicast
          network 10.0.0.5/32
          rd vpn export 192.0.2.1:102
          rt vpn both 65000:102
          export vpn
          import vpn
        exit-address-family

        address-family ipv6 unicast
          network 2001:db8:50::/48
          rd vpn export 192.0.2.1:102
          rt vpn both 65000:102
          export vpn
          import vpn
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
