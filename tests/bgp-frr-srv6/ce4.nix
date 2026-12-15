{
  virtualisation.interfaces.eth1 = {
    vlan = 31;
    assignIP = false;
  };
  networking = {
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          eth1 = {
            addresses = [ "10.0.10.3/31" ];
            link = {
              state = "up";
              kind = "physical";
            };
          };
          loopback = {
            addresses = [
              "10.0.0.4/32"
              "2001:db8:40::100/128"
            ];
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
      };
    };
    firewall.extraCommands = ''
      iptables -I INPUT -p 89 -j ACCEPT
      ip6tables -I INPUT -p 89 -j ACCEPT

      ip6tables -A INPUT -p icmpv6 --icmpv6-type 130 -j ACCEPT # MLD Query
      ip6tables -A INPUT -p icmpv6 --icmpv6-type 131 -j ACCEPT # MLD Report
      ip6tables -A INPUT -p icmpv6 --icmpv6-type 132 -j ACCEPT # MLD Done
    '';
  };
  services.bird = {
    enable = true;
    config = ''
      log syslog all;
      router id 10.0.0.4;

      protocol device {
        scan time 10;
      }

      protocol kernel kernel4 {
        ipv4 {
          import none;
          export all;
        };
      }
      protocol kernel kernel6 {
        ipv6 {
          import none;
          export all;
        };
      }

      protocol static static4 {
        ipv4;
      }
      protocol static static6 {
        ipv6;
        route 2001:db8:40::/48 blackhole;
      }

      protocol ospf v2 ospf4 {
        ipv4 {
          export all;
        };
        area 0 {
          interface "loopback" {
            stub yes;
          };
          interface "eth1" {
            wait 5;
          };
        };
      }
      protocol ospf v3 ospf6 {
        ipv6 {
          export all;
        };
        area 0 {
          interface "eth1" {
            wait 5;
          };
        };
      }
    '';
  };
}
