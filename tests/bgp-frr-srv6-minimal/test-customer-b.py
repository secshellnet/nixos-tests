with subtest("Verify customer B routers are operational"):
  for m in [ ce3, ce4 ]:
    m.wait_for_unit("network.target")
  ce3.wait_for_unit("frr.service")
  ce4.wait_for_unit("bird.service")


with subtest("Verify OSPF adjacencies with customer B CEs are established and routes are received"):
  pe1.wait_until_succeeds("vtysh -c 'show ip ospf vrf B neighbor' | grep '10.0.0.3.*eth3'")
  pe1.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B neighbor' | grep '10.0.0.3.*eth3'")

  pe3.wait_until_succeeds("vtysh -c 'show ip ospf vrf B neighbor' | grep '10.0.0.4.*eth3'")
  pe3.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B neighbor' | grep '10.0.0.4.*eth3'")

  pe1.wait_until_succeeds("vtysh -c 'show ip ospf vrf B route' | grep '10.0.0.3'")
  pe1.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B route' | grep '2001:db8:30::/48'")

  pe3.wait_until_succeeds("vtysh -c 'show ip ospf vrf B route' | grep '10.0.0.4'")
  pe3.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B route' | grep '2001:db8:40::/48'")


with subtest("Verify the expected routes of customer B are present in the global VPN table"):
  pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.3/32\\s*10.0.10.1@[0-9][0-9]*<'")
  pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:30::/48\\s*fe80::5054:ff:fe12:b03@[0-9][0-9]*<'")

  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.4/32\\s*10.0.10.3@[0-9][0-9]*<'")
  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:40::/48\\s*fe80::5054:ff:fe12:1f04@[0-9][0-9]*<'")


with subtest("Customer B end to end test"):
  ce3.wait_until_succeeds("ping -c 1 10.0.0.4")
  ce3.wait_until_succeeds("ping -c 1 2001:db8:40::100")
  ce4.wait_until_succeeds("ping -c 1 10.0.0.3")
  ce4.wait_until_succeeds("ping -c 1 2001:db8:30::100")


with subtest("Customer A cannot reach Customer B"):
  ce1.fail("ping -c 1 10.0.0.3")
  ce1.fail("ping -c 1 2001:db8:30::100")
  ce1.fail("ping -c 1 10.0.0.4")
  ce1.fail("ping -c 1 2001:db8:40::100")

  ce2.fail("ping -c 1 10.0.0.3")
  ce2.fail("ping -c 1 2001:db8:30::100")
  ce2.fail("ping -c 1 10.0.0.4")
  ce2.fail("ping -c 1 2001:db8:40::100")
