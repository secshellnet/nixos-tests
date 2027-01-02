# Software Components

| Test Name                                 | Tested Software Components            |
|-------------------------------------------|---------------------------------------|
| bgp-bird-tcpao                            | BIRD3                                 | <!-- Add FRR when TCP-AO is supported -->
| bgp-extended-nexthop                      | FRR, BIRD3, GoBGP                     |
| bgp-frr-unnumbered                        | FRR                                   | <!-- Add BIRD when unnumbered peerings are supported -->
| bgp-frr-vpn-route-leak                    | FRR                                   |
| bgp-frr-srv6                              | ifstate, systemd-networkd, FRR, BIRD3 | <!-- Neither BIRD nor GoBGP supports the SRv6 functionality we need, so our provider network relies on FRR -->
| bgp-md5                                   | FRR, BIRD3                            |
| bgp-prefsource                            | FRR, BIRD3                            |
| bgp-simple                                | FRR, BIRD3, GoBGP                     |
| bgp-ttl-security                          | FRR, BIRD3                            |
| dhcpv4                                    | Kea DHCP Server, dhclient             | <!-- Extend by NetworkManager/systemd-networkd clients -->
| dns-knot                                  | Knot DNS Server                       |
| dns-knot-dnssec                           | Knot DNS Server                       |
| dns-knot-xfr                              | Knot DNS Server                       |
| dns-knot-xfr-dnssec                       | Knot DNS Server                       |
| dns-knot-xfr-tsig                         | Knot DNS Server                       |
| dns-knot-xfr-tsig-explicit-notify         | Knot DNS Server                       |
| firewall-int                              | nftables                              |
| firewall-forward-int                      | nftables                              |
| ipsec-transport                           | strongswan                            |
| nat64-dns64                               | Jool, BIND9                           |
| ospf                                      | FRR, BIRD3                            |
| ping6-local-link                          |                                       |
