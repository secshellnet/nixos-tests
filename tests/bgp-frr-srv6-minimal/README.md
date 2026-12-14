# bgp-frr-srv6-minimal

This integration test uses a minimal topology to verify IPv6 Segment Routing (SRv6) behavior end to end.

The topology consists of two provider routers and one customer. The provider network uses IPv6, while the customer network supports both IPv4 and IPv6.

```mermaid
flowchart LR
  CE1 --10--- PE1 --20--- PE2 --30--- CE2
```

| System |  ASN  | IPv6 Network / (lo Addresses) | Routing Daemon   |
|--------|-------|-------------------------------|------------------|
| CE1    | 65001 | 2001:db8:10::/48 (lo: ::100)  | FRR (bgpd)       |
| PE1    | 65000 | 2001:db8:1::/48 (lo: :ffff::1)| FRR (isisd,bgpd) |
| PE2    | 65000 | 2001:db8:2::/48 (lo: :ffff::1)| FRR (isisd,bgpd) |
| CE2    | 65002 | 2001:db8:20::/48 (lo: ::100)  | FRR (bgpd)       |
