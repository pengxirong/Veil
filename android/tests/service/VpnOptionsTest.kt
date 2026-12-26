package com.follow.clash.service.models

import com.follow.clash.common.AccessControlMode
import com.follow.clash.service.VpnService
import com.google.gson.JsonParser
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

private fun optionsWithRoutes(routeAddress: List<String>) = VpnOptions(
    enable = true,
    port = 7890,
    ipv6 = true,
    dnsHijacking = false,
    accessControlProps = AccessControlProps(
        enable = false,
        mode = AccessControlMode.ACCEPT_SELECTED,
        acceptList = emptyList(),
        rejectList = emptyList(),
    ),
    allowBypass = false,
    systemProxy = true,
    bypassDomain = emptyList(),
    stack = "gvisor",
    routeAddress = routeAddress,
)

class ToCIDRTest {
    @Test
    fun `parses an IPv4 network`() {
        val cidr = "192.168.1.0/24".toCIDR()

        assertTrue(cidr.address is Inet4Address)
        assertEquals("192.168.1.0", cidr.address.hostAddress)
        assertEquals(24, cidr.prefixLength)
    }

    @Test
    fun `parses an IPv6 network`() {
        val cidr = "fd00::/8".toCIDR()

        assertTrue(cidr.address is Inet6Address)
        assertEquals(8, cidr.prefixLength)
    }

    @Test
    fun `accepts the boundary prefix lengths`() {
        assertEquals(0, "0.0.0.0/0".toCIDR().prefixLength)
        assertEquals(32, "10.0.0.1/32".toCIDR().prefixLength)
        assertEquals(0, "::/0".toCIDR().prefixLength)
        assertEquals(128, "fd00::1/128".toCIDR().prefixLength)
    }

    @Test
    fun `rejects an address without a prefix`() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0".toCIDR()
        }
        assertTrue(error.message!!.contains("Invalid CIDR format"))
    }

    @Test
    fun `rejects an address with too many segments`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/24/8".toCIDR()
        }
    }

    @Test
    fun `rejects a non-numeric prefix`() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/abc".toCIDR()
        }
        assertTrue(error.message!!.contains("Invalid prefix length"))
    }

    @Test
    fun `rejects an IPv4 prefix above 32`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/33".toCIDR()
        }
    }

    @Test
    fun `rejects an IPv6 prefix above 128`() {
        assertThrows(IllegalArgumentException::class.java) {
            "fd00::/129".toCIDR()
        }
    }

    @Test
    fun `rejects a negative prefix`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/-1".toCIDR()
        }
    }
}

class RouteAddressTest {
    @Test
    fun `splits a mixed route list by address family`() {
        val options = optionsWithRoutes(
            listOf("192.168.1.0/24", "fd00::/8", "10.0.0.0/8", "2000::/3"),
        )

        val ipv4 = options.getIpv4RouteAddress()
        val ipv6 = options.getIpv6RouteAddress()

        assertEquals(2, ipv4.size)
        assertEquals(2, ipv6.size)
        assertTrue(ipv4.all { it.address is Inet4Address })
        assertTrue(ipv6.all { it.address is Inet6Address })
    }

    @Test
    fun `returns empty lists for an empty route list`() {
        val options = optionsWithRoutes(emptyList())

        assertTrue(options.getIpv4RouteAddress().isEmpty())
        assertTrue(options.getIpv6RouteAddress().isEmpty())
    }

    @Test
    fun `preserves the configured order within a family`() {
        val options = optionsWithRoutes(
            listOf("10.0.0.0/8", "fd00::/8", "192.168.0.0/16"),
        )

        assertEquals(
            listOf(8, 16),
            options.getIpv4RouteAddress().map { it.prefixLength },
        )
    }

    @Test
    fun `propagates a malformed entry instead of silently dropping it`() {
        val options = optionsWithRoutes(listOf("192.168.1.0/24", "not-a-cidr"))

        assertThrows(IllegalArgumentException::class.java) {
            options.getIpv4RouteAddress()
        }
    }
}

class TunOptionsTest {
    @Test
    fun `an unset mtu falls back to the core default`() {
        assertEquals(1500, optionsWithRoutes(emptyList()).tunMtu)
        assertEquals(1500, optionsWithRoutes(emptyList()).copy(mtu = -1).tunMtu)
        assertEquals(1400, optionsWithRoutes(emptyList()).copy(mtu = 1400).tunMtu)
        assertEquals(9000, optionsWithRoutes(emptyList()).copy(mtu = 9000).tunMtu)
        assertEquals(1280, optionsWithRoutes(emptyList()).copy(mtu = 576).tunMtu)
        assertEquals(65535, optionsWithRoutes(emptyList()).copy(mtu = 70000).tunMtu)
    }

    @Test
    fun `hands the core the mtu the builder was given`() {
        val options = optionsWithRoutes(emptyList()).copy(congestionController = "bbr")

        val json = JsonParser.parseString(options.tunOptions).asJsonObject

        assertEquals(1500, json["mtu"].asInt)
        assertEquals("bbr", json["congestion-controller"].asString)

        val legacyOptions = options.copy(mtu = 9000)
        val legacyJson = JsonParser.parseString(legacyOptions.tunOptions).asJsonObject
        assertEquals(9000, legacyJson["mtu"].asInt)
    }

    @Test
    fun `a state saved before the options existed still encodes`() {
        val options = optionsWithRoutes(emptyList()).copy(congestionController = null)

        val json = JsonParser.parseString(options.tunOptions).asJsonObject

        assertEquals("", json["congestion-controller"].asString)
    }
}

class TunSubnetGuardTest {
    private val tunSubnet = "172.19.0.1/30".toCIDR()
    private val tunDns = InetAddress.getByName("172.19.0.2")

    @Test
    fun `masks host bits for ipv4 and ipv6 cidrs`() {
        assertEquals("172.19.0.0", tunSubnet.masked().address.hostAddress)
        assertEquals(30, tunSubnet.masked().prefixLength)
        assertEquals("255.255.255.252", "255.255.255.255/30".toCIDR().masked().address.hostAddress)
        assertEquals("0.0.0.0", "172.19.0.1/0".toCIDR().masked().address.hostAddress)
        assertEquals("10.20.30.40", "10.20.30.40/32".toCIDR().masked().address.hostAddress)
        assertEquals(
            InetAddress.getByName("fdfe:dcba:9876::"),
            "fdfe:dcba:9876::1/126".toCIDR().masked().address,
        )
        assertEquals(InetAddress.getByName("::"), "fdfe::1/0".toCIDR().masked().address)
    }

    @Test
    fun `matches subnet boundaries and rejects cross-family or invalid prefixes`() {
        assertTrue(cidrContains(tunSubnet, InetAddress.getByName("172.19.0.1")))
        assertTrue(cidrContains(tunSubnet, tunDns))
        assertFalse(cidrContains(tunSubnet, InetAddress.getByName("172.19.0.4")))
        assertFalse(cidrContains(tunSubnet, InetAddress.getByName("198.18.0.2")))

        val highByteCidr = "192.168.1.200/30".toCIDR()
        assertTrue(cidrContains(highByteCidr, InetAddress.getByName("192.168.1.203")))
        assertFalse(cidrContains(highByteCidr, InetAddress.getByName("192.168.1.204")))

        assertFalse(cidrContains("0.0.0.0/0".toCIDR(), InetAddress.getByName("fdfe::2")))
        assertFalse(cidrContains("::/0".toCIDR(), tunDns))
        assertFalse(cidrContains(CIDR(tunDns, -1), tunDns))
        assertFalse(cidrContains(CIDR(tunDns, 33), tunDns))
    }

    @Test
    fun `re-adds masked tun subnet after bypassPrivateRoute removes 172_16_0_0_12`() {
        val routesWithoutPrivate = listOf(
            "1.0.0.0/8",
            "172.0.0.0/12",
            "172.32.0.0/11",
            "172.64.0.0/10",
            "172.128.0.0/9",
            "173.0.0.0/8",
            "193.0.0.0/8",
        ).map(String::toCIDR)

        assertFalse(routesWithoutPrivate.any { cidrContains(it, tunDns) })
        val ensured = routesWithoutPrivate.ensuringTunSubnet(tunSubnet, tunDns)

        assertEquals(routesWithoutPrivate.size + 1, ensured.size)
        val appended = ensured.last()
        assertEquals("172.19.0.0", appended.address.hostAddress)
        assertEquals(30, appended.prefixLength)
        assertTrue(ensured.any { cidrContains(it, tunDns) })
    }

    @Test
    fun `does not duplicate when dns is already covered`() {
        val coveringLists = listOf(
            listOf("0.0.0.0/0"),
            listOf("172.16.0.0/12"),
            listOf("0.0.0.0/1", "128.0.0.0/2", "192.0.0.0/2"),
            listOf("172.19.0.0/30"),
            listOf("172.19.0.2/32"),
        )
        coveringLists.forEach { raw ->
            val routes = raw.map(String::toCIDR)
            assertEquals(routes, routes.ensuringTunSubnet(tunSubnet, tunDns))
        }
    }

    @Test
    fun `does not inject ipv4 route into an empty ipv4 route list`() {
        val ipv6OnlyOptions = optionsWithRoutes(listOf("2000::/3"))
        val ensured = ipv6OnlyOptions.getIpv4RouteAddress().ensuringTunSubnet(tunSubnet, tunDns)

        assertTrue(ensured.isEmpty())
        assertTrue(emptyList<CIDR>().ensuringTunSubnet(tunSubnet, tunDns).isEmpty())
    }

    @Test
    fun `vpn service uses 172_19_0_1_30 isolated from fake-ip pool`() {
        assertEquals("172.19.0.1/30", VpnService.IPV4_ADDRESS)
        assertEquals("172.19.0.2", VpnService.DNS)

        val serviceSubnet = VpnService.IPV4_ADDRESS.toCIDR()
        val serviceDns = InetAddress.getByName(VpnService.DNS)
        val fakeIpPool = "198.18.0.1/16".toCIDR()

        assertEquals("172.19.0.0", serviceSubnet.masked().address.hostAddress)
        assertTrue(cidrContains(serviceSubnet, serviceDns))
        assertFalse(cidrContains(fakeIpPool, serviceSubnet.address))
        assertFalse(cidrContains(fakeIpPool, serviceDns))
    }

    @Test
    fun `keeps ipv6 tun subnet when fc00_7 is excluded`() {
        val v6Subnet = "fdfe:dcba:9876::1/126".toCIDR()
        val v6Dns = InetAddress.getByName("fdfe:dcba:9876::2")
        val withoutUla = listOf("2000::/3".toCIDR())
        val ensured = withoutUla.ensuringTunSubnet(v6Subnet, v6Dns)

        assertEquals(2, ensured.size)
        assertTrue(ensured.any { cidrContains(it, v6Dns) })
        assertEquals(InetAddress.getByName("fdfe:dcba:9876::"), ensured.last().address)
        assertEquals(126, ensured.last().prefixLength)
    }
}
