with subtest("Verify customer C routers are operational"):
  for m in [ ce5, ce6 ]:
    m.wait_for_unit("network.target")


with subtest("Verify the expected routes of customer C are present in the global VPN table"):
  pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.5/32\\s*0.0.0.0@[0-9][0-9]*<'")
  pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:50::/48\\s*::@[0-9][0-9]*<'")

  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.6/32\\s*0.0.0.0@[0-9][0-9]*<'")
  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:60::/48\\s*::@[0-9][0-9]*<'")


with subtest("Customer C end to end test"):
  ce5.wait_until_succeeds("ping -c 1 10.0.0.6")
  ce5.wait_until_succeeds("ping -c 1 2001:db8:60::100")
  ce6.wait_until_succeeds("ping -c 1 10.0.0.5")
  ce6.wait_until_succeeds("ping -c 1 2001:db8:50::100")
