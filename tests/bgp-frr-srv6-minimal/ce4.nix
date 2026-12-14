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
  };
  services.frr = {
    ospfd.enable = true;
    ospf6d.enable = true;
    config = ''
      ipv6 route 2001:db8:40::/48 reject

      interface loopback
        ip ospf area 0
      exit

      interface eth1
        ip ospf area 0
        ipv6 ospf6 area 0
      exit

      router ospf
        ospf router-id 10.0.0.4

      router ospf6
        ospf6 router-id 10.0.0.4
        redistribute static
    '';
  };
}
