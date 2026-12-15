with subtest("Verify customer A routers are operational"):
  for m in [ ce1, ce2, ce7 ]:
    m.wait_for_unit("network.target")
  ce1.wait_for_unit("frr.service")
  ce2.wait_for_unit("bird.service")
  ce7.wait_for_unit("gobgpd.service")


with subtest("Verify BGP sessions with customer A CEs are established and routes are received"):
  pe1.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv4' | grep '\\*>\\s*10.0.0.1/32\\s*eth1'")
  pe1.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv6' | grep '\\*>\\s*2001:db8:10::/48\\s*eth1'")

  pe2.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv4' | grep '\\*>\\s*10.0.0.7/32\\s*fe80::2'")
  pe2.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv6' | grep '\\*>\\s*2001:db8:70::/48\\s*fe80::2'")

  pe3.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv4' | grep '\\*>\\s*10.0.0.2/32\\s*fe80::5054:ff:fe12:1e02'")
  pe3.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv6' | grep '\\*>\\s*2001:db8:20::/48\\s*fe80::5054:ff:fe12:1e02'")

  ce7.wait_until_succeeds("gobgp neighbor -a ipv4 | grep 'fe80::1%eth1.*Establ'")


with subtest("Verify the expected routes of customer A are present in the global VPN table"):
  pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.1/32\\s*fe80::5054:ff:fe12:a01@[0-9][0-9]*<'")
  pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:10::/48\\s*fe80::5054:ff:fe12:a01@[0-9][0-9]*<'")

  pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.7/32\\s*fe80::2@[0-9][0-9]*<'")
  pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:70::/48\\s*fe80::2@[0-9][0-9]*<'")

  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.2/32\\s*::@[0-9][0-9]*<'")
  pe3.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:20::/48\\s*::@[0-9][0-9]*<'")


with subtest("Customer A end to end test"):
  for m, peers in [
    (ce1, [ ("10.0.0.2", "2001:db8:20::100"), ("10.0.0.7", "2001:db8:70::100") ]),
    (ce2, [ ("10.0.0.1", "2001:db8:10::100"), ("10.0.0.7", "2001:db8:70::100") ]),
    (ce7, [ ("10.0.0.1", "2001:db8:10::100"), ("10.0.0.2", "2001:db8:20::100") ]),
  ]:
    for ipv4, ipv6 in peers:
      m.wait_until_succeeds(f"ping -c 1 {ipv4}")
      m.wait_until_succeeds(f"ping -c 1 {ipv6}")
