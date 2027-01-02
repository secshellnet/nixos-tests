{ lib, pkgs, ... }:
{
  name = "firewall-vrf";

  defaults = {
    services.openssh.enable = true;
    networking = {
      useDHCP = false;
      firewall.enable = false; # don't want to use the nixos firewall module

      nftables = {
        enable = true;
        tables = {
          nixos-fw = {
            enable = true;
            name = "nixos-fw";
            family = "inet";
            content = ''
              chain input-allow {
                icmp type echo-request accept
                # do not allow redirects and node information queries
                icmpv6 type != { nd-redirect, 139 } accept
              }

              chain input {
                type filter hook input priority filter; policy drop;

                iifname lo accept comment "trusted interfaces"

                # Multicast ICMPv6 echo replies get marked as invalid by conntrack.
                # Accept them before conntrack to avoid dropped replies.
                icmpv6 type echo-reply accept

                # Some ICMPv6 types like NDP is untracked
                ct state vmap {
                  invalid : drop,
                  established : accept,
                  related : accept,
                  new : jump input-allow,
                  untracked: jump input-allow,
                }
              }

              chain output-allow {
                icmp type echo-request accept
                icmpv6 type {
                  echo-request,
                  nd-neighbor-solicit, nd-neighbor-advert,
                  nd-router-solicit, nd-router-advert,
                  destination-unreachable, packet-too-big, time-exceeded
                } accept
              }

              chain output {
                type filter hook output priority filter; policy drop;
                oifname lo accept comment "trusted interfaces"

                ct state vmap {
                  established : accept,
                  related : accept,
                  invalid : drop,
                  new : jump output-allow,
                  untracked : jump output-allow
                }

                log level info prefix "output reject: "
                reject
              }

              chain forward-allow {
                icmp type echo-request accept
                icmpv6 type {
                  echo-request,
                  nd-neighbor-solicit, nd-neighbor-advert,
                  nd-router-solicit, nd-router-advert,
                  destination-unreachable, packet-too-big, time-exceeded
                } accept
              }

              chain forward {
                type filter hook forward priority filter; policy drop;

                ct state vmap {
                  established : accept,
                  related : accept,
                  invalid : drop,
                  new : jump forward-allow,
                  untracked : jump forward-allow
                }

                log level info prefix "forward drop: "
              }
            '';
          };
        };
      };
    };
  };

  nodes = {
    machine1 = {
      virtualisation.interfaces.eth1 = {
        vlan = 10;
        assignIP = true;
      };
      networking = {
        interfaces.eth1 = {
          ipv4.routes = [
            {
              address = "192.168.20.0";
              prefixLength = 24;
              via = "192.168.10.3";
            }
          ];
          ipv6.routes = [
            {
              address = "2001:db8:20::";
              prefixLength = 64;
              via = "2001:db8:10::3";
            }
          ];
        };
        nftables.tables.nixos-fw.content = lib.mkAfter ''
          chain input-allow {
            iifname eth1 tcp dport 22 accept
          }

          chain output-allow {
            oifname eth1 tcp dport 22 accept
          }
        '';
      };
    };
    machine2 = {
      virtualisation.interfaces.eth1 = {
        vlan = 20;
        assignIP = true;
      };
      networking = {
        interfaces.eth1 = {
          ipv4.routes = [
            {
              address = "192.168.10.0";
              prefixLength = 24;
              via = "192.168.20.3";
            }
          ];
          ipv6.routes = [
            {
              address = "2001:db8:10::";
              prefixLength = 64;
              via = "2001:db8:20::3";
            }
          ];
        };
        nftables.tables.nixos-fw.content = lib.mkAfter ''
          chain input-allow {
            iifname eth1 tcp dport 22 accept
          }

          chain output-allow {
            oifname eth1 tcp dport 22 accept
          }
        '';
      };
    };
    router = {
      virtualisation.interfaces = {
        eth1 = {
          vlan = 10;
          assignIP = true;
        };
        eth2 = {
          vlan = 20;
          assignIP = true;
        };
      };
      boot.kernel.sysctl = {
        "net.ipv4.ip_forward" = 1;
        "net.ipv6.conf.all.forwarding" = 1;
      };
      networking = {
        localCommands = ''
          ip link add A type vrf table 10
          ip link set eth1 master A
          ip link set A up
          ip -6 address add 2001:db8:10::3/64 dev eth1
          ip -4 route add 192.168.10.0/24 dev A table 20
          ip -6 route add 2001:db8:10::/64 dev A table 20

          ip link add B type vrf table 20
          ip link set eth2 master B
          ip link set B up
          ip -6 address add 2001:db8:20::3/64 dev eth2
          ip -4 route add 192.168.20.0/24 dev B table 10
          ip -6 route add 2001:db8:20::/64 dev B table 10
        '';
        nftables.tables.nixos-fw.content = lib.mkAfter ''
          chain forward-allow {
            ip saddr 192.168.10.1 ip daddr 192.168.20.2 tcp dport 22 accept
            ip6 saddr 2001:db8:10::1 ip6 daddr 2001:db8:20::2 tcp dport 22 accept
            ip saddr 192.168.20.2 ip daddr 192.168.10.1 tcp dport 22 accept
            ip6 saddr 2001:db8:20::2 ip6 daddr 2001:db8:10::1 tcp dport 22 accept
          }

          chain output-allow {
            # I don't understand why this requires rules in the output chain.
            # These are commented out, but are being added during the test:
            #ip saddr 192.168.10.1 ip daddr 192.168.20.2 tcp dport 22 accept
            #ip6 saddr 2001:db8:10::1 ip6 daddr 2001:db8:20::2 tcp dport 22 accept
            #ip saddr 192.168.20.2 ip daddr 192.168.10.1 tcp dport 22 accept
            #ip6 saddr 2001:db8:20::2 ip6 daddr 2001:db8:10::1 tcp dport 22 accept
          }
        '';
      };
    };
  };

  interactive.nodes.router.environment.systemPackages = with pkgs; [
    pwru
    tcpdump
  ];

  testScript = ''
    start_all()

    for m in [machine1, machine2]:
      m.wait_for_unit("network.target")
      m.wait_for_unit("sshd.service")

    router.wait_for_unit("network-local-commands.service")

    with subtest("Verify routers vrf instances can reach each other"):
      router.wait_until_succeeds("ip vrf exec A ping -c 1 192.168.20.3")
      router.wait_until_succeeds("ip vrf exec A ping -c 1 2001:db8:20::3")
      router.wait_until_succeeds("ip vrf exec B ping -c 1 192.168.10.3")
      router.wait_until_succeeds("ip vrf exec B ping -c 1 2001:db8:10::3")

    with subtest("Verify machines can ping each other"):
      machine1.wait_until_succeeds("ping -c 1 192.168.20.2")
      machine2.wait_until_succeeds("ping -c 1 192.168.10.1")
      machine1.wait_until_succeeds("ping -c 1 2001:db8:20::2")
      machine2.wait_until_succeeds("ping -c 1 2001:db8:10::1")

    machine1.fail("nc -z 192.168.20.2 22")
    machine1.fail("nc -z 2001:db8:20::2 22")
    machine2.fail("nc -z 192.168.10.1 22")
    machine2.fail("nc -z 2001:db8:10::1 22")

    router.succeed("nft add rule inet nixos-fw output-allow ip saddr 192.168.10.1 ip daddr 192.168.20.2 tcp dport 22 accept")
    router.succeed("nft add rule inet nixos-fw output-allow ip6 saddr 2001:db8:10::1 ip6 daddr 2001:db8:20::2 tcp dport 22 accept")
    router.succeed("nft add rule inet nixos-fw output-allow ip saddr 192.168.20.2 ip daddr 192.168.10.1 tcp dport 22 accept")
    router.succeed("nft add rule inet nixos-fw output-allow ip6 saddr 2001:db8:20::2 ip6 daddr 2001:db8:10::1 tcp dport 22 accept")

    machine1.wait_until_succeeds("nc -z 192.168.20.2 22")
    machine1.wait_until_succeeds("nc -z 2001:db8:20::2 22")
    machine2.wait_until_succeeds("nc -z 192.168.10.1 22")
    machine2.wait_until_succeeds("nc -z 2001:db8:10::1 22")
  '';
}
