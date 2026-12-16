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

| System  |    Type       | IPv6 Network / (lo Addresses)  | Routing Daemon          |
|---------|---------------|--------------------------------|-------------------------|
| PE1     | ISIS/MP-BGP   | 2001:db8:1::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| PE2     | ISIS/MP-BGP   | 2001:db8:2::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| PE3     | ISIS/MP-BGP   | 2001:db8:3::/48 (lo: :ffff::1) | FRR (`isisd`,`bgpd`)    |
| CE1 (A) | BGP (AS65001) | 2001:db8:10::/48 (lo: ::100)   | FRR (`bgpd`)            |
| CE2 (A) | BGP (AS65001) | 2001:db8:20::/48 (lo: ::100)   | BIRD3                   |
| CE3 (B) | OSPF          | 2001:db8:30::/48 (lo: ::100)   | FRR (`ospfd`, `ospf6d`) |
| CE4 (B) | OSPF          | 2001:db8:40::/48 (lo: ::100)   | BIRD3                   |
| CE5 (C) | static        | 2001:db8:50::/48 (lo: ::100)   |                         |
| CE6 (C) | static        | 2001:db8:60::/48 (lo: ::100)   |                         |
