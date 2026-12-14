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
        '';
      };
    };
  };

  nodes = {
    ce1 = import ./ce1.nix;
    pe1 = import ./pe1.nix;
    pe2 = import ./pe2.nix;
    ce2 = import ./ce2.nix;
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

      for m in [ce1, pe1, pe2, ce2]:
        m.wait_for_unit("network.target")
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
        assert "= 0" in pe1.succeed("sysctl net.ipv4.conf.Customer.rp_filter")
        assert "= 0" in pe2.succeed("sysctl net.ipv4.conf.Customer.rp_filter")


      with subtest("Validate SRv6 SID exist"):
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:1:aaa:64::/128.*seg6local uDT46 table 100'")
        pe2.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:2:aaa:64::/128.*seg6local uDT46 table 100'")


      with subtest("Validate routes are in the global IPv6 VPN table"):
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.1/32\\s*fe80::5054:ff:fe12:a01@5<'")
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:10::/48\\s*fe80::5054:ff:fe12:a01@5<'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 vpn' | grep '\\*>\\s*10.0.0.2/32\\s*fe80::5054:ff:fe12:1e02@5<'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 vpn' | grep '\\*>\\s*2001:db8:20::/48\\s*fe80::5054:ff:fe12:1e02@5<'")


      with subtest("Validate IPv6 routes are received from the CE and are imported into the VRF from other PEs"):
        pe1.wait_until_succeeds("vtysh -c 'show bgp vrf Customer ipv4' | grep '\\*>\\s*10.0.0.1/32\\s*eth1'")
        pe1.wait_until_succeeds("vtysh -c 'show bgp vrf Customer ipv6' | grep '\\*>\\s*2001:db8:10::/48\\s*eth1'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp vrf Customer ipv4' | grep '\\*>\\s*10.0.0.2/32\\s*eth2'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp vrf Customer ipv6' | grep '\\*>\\s*2001:db8:20::/48\\s*eth2'")


      with subtest("Verify IPv6 routes are installed into the Linux kernel"):
        pe1.wait_until_succeeds("vtysh -c 'show ip route vrf Customer' | grep 'B>\\* 10.0.0.1/32.*via fe80::5054:ff:fe12:a01, eth1'")
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route vrf Customer' | grep 'B>\\* 2001:db8:10::/48.*via fe80::5054:ff:fe12:a01, eth1'")
        pe2.wait_until_succeeds("vtysh -c 'show ip route vrf Customer' | grep 'B>\\* 10.0.0.2/32.*via fe80::5054:ff:fe12:1e02, eth2'")
        pe2.wait_until_succeeds("vtysh -c 'show ipv6 route vrf Customer' | grep 'B>\\* 2001:db8:20::/48.*via fe80::5054:ff:fe12:1e02, eth2'")


      with subtest("Verify iBGP sessions are established"):
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:2:ffff::1.*1\\s*1\\s*PE2'")
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:2:ffff::1.*1\\s*1\\s*PE2'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:1:ffff::1.*1\\s*1\\s*PE1'")
        pe2.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:1:ffff::1.*1\\s*1\\s*PE1'")


      with subtest("Customer end to end test"):
        ce1.succeed("ping -c 1 10.0.0.2")
        ce1.succeed("ping -c 1 2001:db8:20::100")
        ce2.succeed("ping -c 1 10.0.0.1")
        ce2.succeed("ping -c 1 2001:db8:10::100")
    '';
}
