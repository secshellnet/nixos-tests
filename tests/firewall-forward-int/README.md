# firewall-forward-int

A simple test implementing rules in the input and output chains of nftables using the interfaces and a router with a forward chain.

When reusing the same chain in a table, nftables merges them automaticly.

```mermaid
flowchart LR
  machine1["<b>machine1</b>\n192.168.10.1\n2001:db8:10::1"] --eth1--- net10["192.168.10.0/24\n2001:db8:10::/64"]@{ shape: cloud } --eth1--- router --eth2--- net20["192.168.20.0/24\n2001:db8:20::/64"]@{ shape: cloud } --eth1--- machine2["<b>machine2</b>\n192.168.20.2\n2001:db8:20::2"]
```