# bgp-frr-srv6-minimal

This integration test uses a minimal topology to verify IPv6 Segment Routing (SRv6) behavior end to end.

The topology consists of two provider routers and two customer. The provider network uses IPv6, while the customer networks supports both IPv4 and IPv6.

```mermaid
flowchart LR
  CE1["CE1 (A)"] --10--- PE1
  CE3["CE3 (B)"] --11--- PE1
  CE5["CE5 (C)"] --20--- PE2
  CE7["CE7 (A)"] --21--- PE2
  PE1 --5--- PE3
  PE3 --30--- CE2["CE2 (A)"]
  PE3 --31--- CE4["CE4 (B)"]
  PE3 --32--- CE6["CE6 (C)"]
  PE1 --6--- PE2
  PE2 --7--- PE3
```

| System  |    Type     |  ASN  | IPv6 Network / (lo Addresses) | Routing Daemon      |
|---------|-------------|-------|-------------------------------|---------------------|
| CE1 (A) | BGP         | 65001 | 2001:db8:10::/48 (lo: ::100)  | FRR (bgpd)          |
| CE3 (B) | OSPF        |       | 2001:db8:30::/48 (lo: ::100)  | FRR (ospfd, ospf6d) |
| CE5 (C) | static      |       | 2001:db8:50::/48 (lo: ::100)  |                     |
| PE1     | ISIS/MP-BGP | 65000 | 2001:db8:1::/48 (lo: :ffff::1)| FRR (isisd,bgpd)    |
| PE2     | ISIS/MP-BGP | 65000 | 2001:db8:2::/48 (lo: :ffff::1)| FRR (isisd,bgpd)    |
| PE3     | ISIS/MP-BGP | 65000 | 2001:db8:3::/48 (lo: :ffff::1)| FRR (isisd,bgpd)    |
| CE2 (A) | BGP         | 65001 | 2001:db8:20::/48 (lo: ::100)  | BIRD3               |
| CE4 (B) | OSPF        |       | 2001:db8:40::/48 (lo: ::100)  | BIRD3               |
| CE6 (C) | static      |       | 2001:db8:60::/48 (lo: ::100)  |                     |
| CE7 (A) | BGP         | 65001 | 2001:db8:70::/48 (lo: ::100)  | GoBGP               |
