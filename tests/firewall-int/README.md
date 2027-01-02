# firewall-int

A simple test implementing rules in the input and output chains of nftables using the interfaces.

When reusing the same chain in a table, nftables merges them automaticly.

```mermaid
flowchart LR
  machine1 --eth1--- net10["192.168.1.0/24\n2001:db8:1::/64"]@{ shape: cloud } --eth1--- machine2
```