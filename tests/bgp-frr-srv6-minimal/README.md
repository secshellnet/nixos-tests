# bgp-frr-srv6-minimal

This integration test uses a minimal topology to verify IPv6 Segment Routing (SRv6) behavior end to end.

The topology consists of two provider routers and two customer. The provider network uses IPv6, while the customer networks supports both IPv4 and IPv6.

```mermaid
flowchart LR
  CE1["CE1 (A)"] --10--- PE1
  CE3["CE3 (B)"] --11--- PE1
  PE1 --20--- PE2
  PE2 --30--- CE2["CE2 (A)"]
  PE2 --31--- CE4["CE4 (B)"]
```

| System  |  ASN  | IPv6 Network / (lo Addresses) | Routing Daemon   |
|---------|-------|-------------------------------|------------------|
| CE1 (A) | 65001 | 2001:db8:10::/48 (lo: ::100)  | FRR (bgpd)       |
| CE2 (B) | 65002 | 2001:db8:20::/48 (lo: ::100)  | FRR (bgpd)       |
| PE1     | 65000 | 2001:db8:1::/48 (lo: :ffff::1)| FRR (isisd,bgpd) |
| PE2     | 65000 | 2001:db8:2::/48 (lo: :ffff::1)| FRR (isisd,bgpd) |
| CE3 (A) | 65001 | 2001:db8:30::/48 (lo: ::100)  | FRR (bgpd)       |
| CE4 (B) | 65002 | 2001:db8:40::/48 (lo: ::100)  | FRR (bgpd)       |
