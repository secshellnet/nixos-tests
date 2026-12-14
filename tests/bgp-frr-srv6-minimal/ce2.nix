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
          eth1.link = {
            state = "up";
            kind = "physical";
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
  services.frr = {
    bgpd.enable = true;
    config = ''
      ip route 10.0.0.2/32 reject
      ipv6 route 2001:db8:20::/48 reject

      router bgp 65001
        bgp router-id 10.0.0.2
        no bgp ebgp-requires-policy
        no bgp default ipv4-unicast
        neighbor eth1 interface remote-as 65000
        neighbor eth1 capability link-local

        address-family ipv4 unicast
          network 10.0.0.2/32
          neighbor eth1 activate
          neighbor eth1 soft-reconfiguration inbound
          ! allow own asn to appear in as path
          neighbor eth1 allowas-in 1
        exit-address-family

        address-family ipv6 unicast
          network 2001:db8:20::/48
          neighbor eth1 activate
          neighbor eth1 soft-reconfiguration inbound
          ! allow own asn to appear in as path
          neighbor eth1 allowas-in 1
        exit-address-family
      exit
    '';
  };
}
