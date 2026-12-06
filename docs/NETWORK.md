# Network

## Current State

Both nodes are expected to be on the same home network. The control plane uses Wi-Fi; the worker is a VirtualBox VM using a bridged adapter over the Windows 11 host's Intel AX211 Wi-Fi. Connectivity between the nodes and bridge behavior have not yet been verified.

## Details to Verify

- LAN subnet, gateway, DHCP server, and DHCP range.
- Addresses assigned to both nodes and whether DHCP reservations are available; this document does not define static addresses.
- Bidirectional connectivity between the control plane and worker, and name resolution.
- Any client/AP isolation, VLANs, firewall rules, or router filtering.
- VirtualBox Wi-Fi bridge stability and behavior after restarting the host or VM.
- Available DNS services and the future method for resolving names under `home.arpa`.
- Wi-Fi coverage and limitations for inter-node traffic and services exposed on the LAN.

## Design Constraints

The cluster network must be designed for Cilium; Wi-Fi is not assumed to meet low-latency or high-reliability requirements. A Kubernetes `LoadBalancer` service is not automatically reachable just because the nodes are on the LAN. Verify the router, Wi-Fi network, and bridge before choosing an address-advertisement method.

Kubernetes CIDRs, ports/firewall rules, service addresses, DNS configuration, and network manifests have not yet been defined. `home.arpa` is the planned internal domain; no services are configured here.
