{ lib, pkgs, ... }:
{
  name = "bgp-frr-srv6-minimal";

  defaults = {
    networking = {
      useDHCP = false;
      firewall = {
        allowedTCPPorts = [ 179 ];
        extraCommands = ''
          ip6tables -I INPUT -m pkttype --pkt-type unicast -j ACCEPT
          ip6tables -I INPUT -m pkttype --pkt-type multicast -j ACCEPT

          iptables -I INPUT -p 89 -j ACCEPT

          iptables -A INPUT -i eth1 -p igmp -j ACCEPT
          iptables -A INPUT -i eth1 -d 224.0.0.5 -j ACCEPT
          iptables -A INPUT -i eth1 -d 224.0.0.6 -j ACCEPT

          ip6tables -I INPUT -p 89 -j ACCEPT

          ip6tables -A INPUT -p icmpv6 --icmpv6-type 130 -j ACCEPT # MLD Query
          ip6tables -A INPUT -p icmpv6 --icmpv6-type 131 -j ACCEPT # MLD Report
          ip6tables -A INPUT -p icmpv6 --icmpv6-type 132 -j ACCEPT # MLD Done
          ip6tables -A INPUT -i eth1 -d ff02::5 -j ACCEPT
          ip6tables -A INPUT -i eth1 -d ff02::6 -j ACCEPT
        '';
      };
    };
  };

  nodes = {
    ce1 = import ./ce1.nix;
    ce3 = import ./ce3.nix;
    ce5 = import ./ce5.nix;
    pe1 = import ./pe1.nix;
    pe2 = import ./pe2.nix;
    ce2 = import ./ce2.nix;
    ce4 = import ./ce4.nix;
    ce6 = import ./ce6.nix;
  };

  interactive.nodes = lib.listToAttrs (
    map
      (name: {
        inherit name;
        value.environment.systemPackages = with pkgs; [
          tcpdump
          pwru
        ];
      })
      [
        "pe1"
        "pe2"
      ]
  );

  testScript =
    let
      jq = lib.getExe pkgs.jq;
    in
    ''
      start_all()

      for m in [ce1, ce3, ce5, pe1, pe2, ce2, ce4, ce6]:
        m.wait_for_unit("network.target")

      for m in [ce1, ce3, pe1, pe2, ce2, ce4]:
        m.wait_for_unit("frr.service")


      with subtest("Ensure ip rule reconfiguration on PE worked"):
        for m in [pe1, pe2]:
          m.fail("ip -4 --json rule | ${jq} -e 'any(.[]; .priority == 0)'")
          m.fail("ip -6 --json rule | ${jq} -e 'any(.[]; .priority == 0)'")
          m.succeed("ip -6 --json rule | ${jq} -e 'map(select(.priority == 500)) | length == 1'")


      with subtest("Ensure IS-IS found neighbors"):
        for m, interface in [
          (pe1, "eth2"), (pe2, "eth1"),
        ]:
          m.wait_until_succeeds(f"""
            vtysh -c 'show isis neighbor json' | ${jq} -e -r '.areas[].circuits[] | select(.interface == "{interface}") | .state == "Up"'
          """)


      with subtest("Ensure IS-IS has ipv6 route"):
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route isis' | grep 'I>\\* 2001:db8:2::/48'")
        pe2.wait_until_succeeds("vtysh -c 'show ipv6 route isis' | grep 'I>\\* 2001:db8:1::/48'")


      with subtest("Ensure PE can ping each other"):
        pe1.wait_until_succeeds("ping -c 1 2001:db8:2:ffff::1")
        pe2.wait_until_succeeds("ping -c 1 2001:db8:1:ffff::1")


      with subtest("Ensure seg6 is enabled on interfaces towards provider network"):
        assert "= 1" in pe1.succeed("sysctl net.ipv6.conf.eth2.seg6_enabled")
        assert "= 1" in pe2.succeed("sysctl net.ipv6.conf.eth1.seg6_enabled")


      with subtest("Ensure rp_filter is disabled on vrf interfaces (required for ipv4 forwarding)"):
        assert "= 0" in pe1.succeed("sysctl net.ipv4.conf.A.rp_filter")
        assert "= 0" in pe1.succeed("sysctl net.ipv4.conf.B.rp_filter")
        assert "= 0" in pe1.succeed("sysctl net.ipv4.conf.C.rp_filter")
        assert "= 0" in pe2.succeed("sysctl net.ipv4.conf.A.rp_filter")
        assert "= 0" in pe2.succeed("sysctl net.ipv4.conf.B.rp_filter")
        assert "= 0" in pe2.succeed("sysctl net.ipv4.conf.C.rp_filter")

      with subtest("Validate SRv6 SID exist"):
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:1:aaa:64::/128.*seg6local uDT46 table 100'")
        pe2.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:2:aaa:64::/128.*seg6local uDT46 table 100'")


      with subtest("Validate sessions to the CE is up and routes are being received"):
        with subtest("Customer A (BGP)"):
          pe1.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv4' | grep '\\*>\\s*10.0.0.1/32\\s*eth1'")
          pe1.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv6' | grep '\\*>\\s*2001:db8:10::/48\\s*eth1'")

          pe2.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv4' | grep '\\*>\\s*10.0.0.2/32\\s*eth2'")
          pe2.wait_until_succeeds("vtysh -c 'show bgp vrf A ipv6' | grep '\\*>\\s*2001:db8:20::/48\\s*eth2'")

        with subtest("Customer B (OSPF)"):
          pe1.wait_until_succeeds("vtysh -c 'show ip ospf vrf B neighbor' | grep '10.0.0.3.*eth3'")
          pe1.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B neighbor' | grep '10.0.0.3.*eth3'")
          pe1.wait_until_succeeds("vtysh -c 'show ip ospf vrf B route' | grep '10.0.0.3'")
          pe1.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B route' | grep '2001:db8:30::/48'")

          pe2.wait_until_succeeds("vtysh -c 'show ip ospf vrf B neighbor' | grep '10.0.0.4.*eth3'")
          pe2.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B neighbor' | grep '10.0.0.4.*eth3'")
          pe2.wait_until_succeeds("vtysh -c 'show ip ospf vrf B route' | grep '10.0.0.4'")
          pe2.wait_until_succeeds("vtysh -c 'show ipv6 ospf6 vrf B route' | grep '2001:db8:40::/48'")


      with subtest("Validate routes are in the global VPN table"):
        with subtest("Customer A (BGP)"):
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.1/32\\s*fe80::5054:ff:fe12:a01@7<'")
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:10::/48\\s*fe80::5054:ff:fe12:a01@7<'")

          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.2/32\\s*fe80::5054:ff:fe12:1e02@7<'")
          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:20::/48\\s*fe80::5054:ff:fe12:1e02@7<'")

        with subtest("Customer B (OSPF)"):
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.3/32\\s*10.0.10.1@8<'")
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:30::/48\\s*fe80::5054:ff:fe12:b03@8<'")

          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.4/32\\s*10.0.10.3@8<'")
          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:40::/48\\s*fe80::5054:ff:fe12:1f04@8<'")

        with subtest("Customer C (static)"):
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.5/32\\s*0.0.0.0@9<'")
          pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:50::/48\\s*::@9<'")

          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.6/32\\s*0.0.0.0@9<'")
          pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:60::/48\\s*::@9<'")


      with subtest("Verify routes are installed into the Linux kernel"):
        with subtest("Customer A (BGP)"):
          pe1.wait_until_succeeds("vtysh -c 'show ip route vrf A' | grep 'B>\\* 10.0.0.1/32.*via fe80::5054:ff:fe12:a01, eth1'")
          pe1.wait_until_succeeds("vtysh -c 'show ipv6 route vrf A' | grep 'B>\\* 2001:db8:10::/48.*via fe80::5054:ff:fe12:a01, eth1'")

          pe2.wait_until_succeeds("vtysh -c 'show ip route vrf A' | grep 'B>\\* 10.0.0.2/32.*via fe80::5054:ff:fe12:1e02, eth2'")
          pe2.wait_until_succeeds("vtysh -c 'show ipv6 route vrf A' | grep 'B>\\* 2001:db8:20::/48.*via fe80::5054:ff:fe12:1e02, eth2'")

        with subtest("Customer B (OSPF)"):
          pe1.wait_until_succeeds("vtysh -c 'show ip route vrf B' | grep 'O>\\* 10.0.0.3/32.*via 10.0.10.1, eth3'")
          pe1.wait_until_succeeds("vtysh -c 'show ipv6 route vrf B' | grep 'O>\\* 2001:db8:30::/48.*via fe80::5054:ff:fe12:b03, eth3'")

          pe2.wait_until_succeeds("vtysh -c 'show ip route vrf B' | grep 'O>\\* 10.0.0.4/32.*via 10.0.10.3, eth3'")
          pe2.wait_until_succeeds("vtysh -c 'show ipv6 route vrf B' | grep 'O>\\* 2001:db8:40::/48.*via fe80::5054:ff:fe12:1f04, eth3'")


      with subtest("Verify iBGP sessions are established"):
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:2:ffff::1.*4\\s*4\\s*PE2'")
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:2:ffff::1.*3\\s*3\\s*PE2'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:1:ffff::1.*4\\s*4\\s*PE1'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:1:ffff::1.*3\\s*3\\s*PE1'")


      with subtest("Customer A end to end test"):
        ce1.succeed("ping -c 1 10.0.0.2")
        ce1.succeed("ping -c 1 2001:db8:20::100")
        ce2.succeed("ping -c 1 10.0.0.1")
        ce2.succeed("ping -c 1 2001:db8:10::100")


      with subtest("Customer B end to end test"):
        ce3.succeed("ping -c 1 10.0.0.4")
        ce3.succeed("ping -c 1 2001:db8:40::100")
        ce4.succeed("ping -c 1 10.0.0.3")
        ce4.succeed("ping -c 1 2001:db8:30::100")


      with subtest("Customer A cannot reach Customer B"):
        ce1.fail("ping -c 1 10.0.0.3")
        ce1.fail("ping -c 1 2001:db8:30::100")
        ce1.fail("ping -c 1 10.0.0.4")
        ce1.fail("ping -c 1 2001:db8:40::100")

        ce2.fail("ping -c 1 10.0.0.3")
        ce2.fail("ping -c 1 2001:db8:30::100")
        ce2.fail("ping -c 1 10.0.0.4")
        ce2.fail("ping -c 1 2001:db8:40::100")


      with subtest("Customer C end to end test"):
        ce5.succeed("ping -c 1 10.0.0.6")
        ce5.succeed("ping -c 1 2001:db8:60::100")
        ce6.succeed("ping -c 1 10.0.0.5")
        ce6.succeed("ping -c 1 2001:db8:50::100")
    '';
}
