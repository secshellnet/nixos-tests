{
  virtualisation.interfaces.eth1 = {
    vlan = 30;
    assignIP = false;
  };
  networking = {
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          eth1 = {
            addresses = [ "fe80::2" ];
            link = {
              state = "up";
              kind = "physical";
            };
          };
          loopback = {
            addresses = [
              "10.0.0.2/32"
              "2001:db8:20::100/128"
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
    firewall.allowedTCPPorts = [ 179 ];
  };
  services.bird = {
    enable = true;
    config = ''
      log syslog all;
      router id 10.0.0.2;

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

        route 10.0.0.2/32 unreachable;
      }

      protocol static static6 {
        ipv6;

        route 2001:db8:20::/48 unreachable;
      }

      protocol bgp provider {
        local as 65001;
        neighbor fe80::1 as 65000;
        interface "eth1";

        # allow own asn to appear in as path
        allow local as 1;

        ipv4 {
          extended next hop on;
          import all;
          export all;
        };

        ipv6 {
          import all;
          export all;
        };
      }
    '';
  };
}
