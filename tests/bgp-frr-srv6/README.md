# bgp-frr-srv6

This test topology connects three customer networks through a ipv6 only provider core using
IPv6 Segment Routing (SRv6). The provider edge routers (PE1, PE2, and PE3) use IS-IS and MP-BGP
(AS65000). Customer edge routers use different routing protocols, allowing the test to exercise
routing interoperability across the core.

```mermaid
flowchart LR
  CE1["CE1 (A)"] --10--- PE1
  CE3["CE3 (B)"] --11--- PE1
  CE5["CE5 (C)"] --20--- PE2
  PE1 --5--- PE3
  PE3 --30--- CE2["CE2 (A)"]
  PE3 --31--- CE4["CE4 (B)"]
  PE3 --32--- CE6["CE6 (C)"]
  PE1 --6--- PE2
  PE2 --7--- PE3
```

| System  |    Type       | IPv4 Loopback | IPv6 Network / (lo Addresses)  | Routing Daemon          |
|---------|---------------|---------------|--------------------------------|-------------------------|
| PE1     | IS-IS/MP-BGP  | 192.0.2.1 (*) | 2001:db8:1::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| PE2     | IS-IS/MP-BGP  | 192.0.2.2 (*) | 2001:db8:2::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| PE3     | IS-IS/MP-BGP  | 192.0.2.3 (*) | 2001:db8:3::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| CE1 (A) | BGP (AS65001) | 10.0.0.1      | 2001:db8:10::/48 (lo: ::100)   | FRR (`bgpd`)            |
| CE2 (A) | BGP (AS65001) | 10.0.0.2      | 2001:db8:20::/48 (lo: ::100)   | BIRD3                   |
| CE3 (B) | OSPF          | 10.0.0.3      | 2001:db8:30::/48 (lo: ::100)   | FRR (`ospfd`, `ospf6d`) |
| CE4 (B) | OSPF          | 10.0.0.4      | 2001:db8:40::/48 (lo: ::100)   | BIRD3                   |
| CE5 (C) | static        | 10.0.0.5      | 2001:db8:50::/48 (lo: ::100)   |                         |
| CE6 (C) | static        | 10.0.0.6      | 2001:db8:60::/48 (lo: ::100)   |                         |

\* Only used for BGP Router ID / IS-IS ISO Network Address

## Resources
This test was only possible because of these blog posts:

- https://onvox.net/2022/06/27/srv6-frr/
- https://onvox.net/2024/02/01/srv6-vyos/
- https://onvox.net/2024/12/16/srv6-frr/
- https://onvox.net/2024/12/26/srv6-vyos-revisit/
- https://bun.pages.forge.hefr.ch/docs/netsimulation/FRR/srv6/
- https://lwn.net/Articles/823946/
- https://srv6.md/implementations/linux-kernel/
- https://oneuptime.com/blog/post/2026-03-20-configure-srv6-linux-iproute2/view
- https://www.linkedin.com/pulse/poc-frrouting-srv6-l3vpn-ipv4-ipv6and-wireguard-vpn-gonzalez-diaz
- https://github.com/rodonile/clab-srv6-frr
