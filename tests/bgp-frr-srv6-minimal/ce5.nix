{
  virtualisation.interfaces.eth1 = {
    vlan = 12;
    assignIP = false;
  };
  networking = {
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          eth1 = {
            addresses = [ "fe80::2/64" ];
            link = {
              state = "up";
              kind = "physical";
            };
          };
          loopback = {
            addresses = [
              "10.0.0.5/32"
              "2001:db8:50::100/128"
            ];
            link = {
              state = "up";
              kind = "dummy";
            };
          };
        };
        routing.routes = [
          {
            to = "0.0.0.0/0";
            dev = "eth1";
            via = "fe80::1";
          }
          {
            to = "::/0";
            dev = "eth1";
            via = "fe80::1";
          }
        ];
        sysctl.all = {
          ipv4.forwarding = 1;
          ipv6.forwarding = 1;
        };
      };
    };
  };
}
