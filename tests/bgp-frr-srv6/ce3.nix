{
  virtualisation.interfaces.eth1 = {
    vlan = 11;
    assignIP = false;
  };
  networking = {
    ifstate = {
      enable = true;
      settings = {
        parameters.ignore.ifname = [ "eth0" ];
        interfaces = {
          eth1 = {
            addresses = [ "10.0.10.1/31" ];
            link = {
              state = "up";
              kind = "physical";
            };
          };
          loopback = {
            addresses = [
              "10.0.0.3/32"
              "2001:db8:30::100/128"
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
  services.frr = {
    ospfd.enable = true;
    ospf6d.enable = true;
    config = ''
      ipv6 route 2001:db8:30::/48 reject

      interface loopback
        ip ospf area 0
      exit

      interface eth1
        ip ospf area 0
        ipv6 ospf6 area 0
      exit

      router ospf
        ospf router-id 10.0.0.3

      router ospf6
        ospf6 router-id 10.0.0.3
        redistribute static
    '';
  };
}
