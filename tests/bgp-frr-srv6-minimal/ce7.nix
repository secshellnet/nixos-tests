{ inputs }:
{
  imports = [ inputs.gobgp.nixosModules.gobgp ];
  virtualisation.interfaces.eth1 = {
    vlan = 21;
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
              "10.0.0.7/32"
              "2001:db8:70::100/128"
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
  services.gobgpd = {
    enable = true;
    zebra = true;
    config = {
      global = {
        as = 65001;
        router-id = "10.0.0.7";
      };
      static-paths = {
        "loopback-ipv4".prefix = "10.0.0.7/32";
        "customer-ipv6".prefix = "2001:db8:70::/48";
      };
      neighbors."pe" = {
        neighbor-address = "fe80::1%eth1";
        peer-as = 65000;
        transport.local-address = "fe80::2%eth1";
        as-path-options.allow-own-as = 1;
        afi-safis = {
          "ipv4-unicast" = { };
          "ipv6-unicast" = { };
        };
      };
    };
  };
}
