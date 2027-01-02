{ lib, ... }:
{
  name = "firewall-int";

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
                  echo-request, echo-reply,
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

                log level info
                reject
              }

              chain forward {
                type filter hook forward priority filter; policy drop;
              }
            '';
          };
        };
      };
    };
  };

  nodes = {
    machine1 = {
      networking.nftables.tables.nixos-fw.content = lib.mkAfter ''
        chain input-allow {
          iifname eth1 tcp dport 22 accept
        }

        chain output-allow {
          oifname eth1 tcp dport 22 accept
        }
      '';
    };
    machine2 = {
      networking.nftables.tables.nixos-fw.content = lib.mkAfter ''
        chain input-allow {
          iifname eth1 tcp dport 22 accept
        }

        chain output-allow {
          oifname eth1 tcp dport 22 accept
        }
      '';
    };
  };

  testScript = ''
    start_all()

    for m in [machine1, machine2]:
      m.wait_for_unit("network.target")
      m.wait_for_unit("sshd.service")

    machine1.wait_until_succeeds("nc -z 192.168.1.2 22")
    machine2.wait_until_succeeds("nc -z 192.168.1.1 22")
  '';
}
