{ lib, pkgs, ... }:
{
  name = "bgp-frr-srv6-minimal";

  defaults.networking.useDHCP = false;

  nodes = {
    pe1 = import ./pe1;
    pe3 = import ./pe3;

    # bgp
    ce1 = import ./ce1.nix;
    ce2 = import ./ce2.nix;

    # ospf
    ce3 = import ./ce3.nix;
    ce4 = import ./ce4.nix;

    # static
    ce5 = import ./ce5.nix;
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
        "pe3"
      ]
  );

  testScript =
    let
      jq = lib.getExe pkgs.jq;
    in
    ''
      start_all()


      with subtest("Verify provider routers are operational"):
        for m in [ pe1, pe3 ]:
          m.wait_for_unit("network.target")
          m.wait_for_unit("frr.service")


      with subtest("Verify IP rule reconfiguration on the PE succeeded"):
        for m in [ pe1, pe3 ]:
          m.fail("ip -4 --json rule | ${jq} -e 'any(.[]; .priority == 0)'")
          m.fail("ip -6 --json rule | ${jq} -e 'any(.[]; .priority == 0)'")
          m.succeed("ip -6 --json rule | ${jq} -e 'map(select(.priority == 500)) | length != 0'")


      provider_facing_interfaces = [ (pe1, "eth2"), (pe3, "eth1") ]


      with subtest("Verify seg6 is enabled on interfaces facing the provider network"):
        for m, interface in provider_facing_interfaces:
          assert "= 1" in m.succeed(f"sysctl net.ipv6.conf.{interface}.seg6_enabled")


      with subtest("Verify IS-IS neighbors are discovered"):
        for m, interface in provider_facing_interfaces:
          m.wait_until_succeeds(f"""
            vtysh -c 'show isis neighbor json' | ${jq} -e -r '.areas[].circuits[] | select(.interface == "{interface}") | .state == "Up"'
          """)


      with subtest("Verify IS-IS has installed the expected IPv6 route"):
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route isis' | grep 'I>\\* 2001:db8:3::/48'")
        pe3.wait_until_succeeds("vtysh -c 'show ipv6 route isis' | grep 'I>\\* 2001:db8:1::/48'")


      with subtest("Verify the PEs can ping each other"):
        pe1.wait_until_succeeds("ping -c 1 2001:db8:3:ffff::1")
        pe3.wait_until_succeeds("ping -c 1 2001:db8:1:ffff::1")


      with subtest("Verify reverse-path filtering (rp_filter) is disabled on VRF interfaces for IPv4 forwarding"):
        for m in [pe1, pe3]:
          for vrf in ["A", "B", "C"]:
            assert "= 0" in m.succeed(f"sysctl net.ipv4.conf.{vrf}.rp_filter")


      with subtest("Verify the SRv6 SIDs exist"):
        pe1.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:1:aaa:64::/128.*seg6local uDT46 table 100'")
        pe3.wait_until_succeeds("vtysh -c 'show ipv6 route bgp' | grep 'B>\\* 2001:db8:3:aaa:64::/128.*seg6local uDT46 table 100'")


      with subtest("Verify iBGP sessions are established"):
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:3:ffff::1.*[0-9]\\s*[0-9]\\s*PE3'")
        pe1.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:3:ffff::1.*[0-9]\\s*[0-9]\\s*PE3'")
        pe3.wait_until_succeeds("vtysh -c 'show bgp ipv4 summary' | grep '2001:db8:1:ffff::1.*[0-9]\\s*[0-9]\\s*PE1'")
        pe3.wait_until_succeeds("vtysh -c 'show bgp ipv6 summary' | grep '2001:db8:1:ffff::1.*[0-9]\\s*[0-9]\\s*PE1'")
    ''
    + (builtins.readFile ./test-customer-a.py)
    + (builtins.readFile ./test-customer-b.py)
    + (builtins.readFile ./test-customer-c.py);
}
