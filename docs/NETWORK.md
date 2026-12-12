# Network

## Current State

- `k8s-master`: kubeadm control plane.
- `gitops-worker`: Kubernetes worker in a VirtualBox VM.
- Tailscale provides overlay connectivity between the machines.
- Calico v3.28.0 is the CNI.
- Pod CIDR: `10.244.0.0/16`.
- Calico uses IP-in-IP with `ipipMode: Always`.
- Calico manages Pod networking and routing between nodes.
- Communication between nodes depends on Tailscale allowing the IP-in-IP protocol in its policy.

Tailscale and Calico operate at different levels: Tailscale connects the machines, while Calico builds and routes the Kubernetes Pod network across those machines.

## Logical Schema

```mermaid
flowchart LR
  Master["k8s-master<br/>kubeadm control plane"]
  Worker["gitops-worker<br/>Kubernetes worker"]
  Pods["Pod network 10.244.0.0/16"]

  Master <-->|Tailscale overlay| Worker
  Master -. IP-in-IP Always .-> Pods
  Worker -. IP-in-IP Always .-> Pods
  Pods -. Calico routing .-> Master
  Pods -. Calico routing .-> Worker
```

Exact host, overlay and Pod IP addresses are not stored in this repository.

## Policy Requirements

- Tailscale must permit IP-in-IP traffic required for inter-node Calico communication.
- Host, Pod and Service connectivity must be tested bidirectionally after network-policy or overlay changes.
- Do not assume firewall, bridge or host behavior; verify it before changing restrictions.
- Do not commit private IP addresses, Tailscale addresses, keys or tokens.

## Details to Verify

- Effective Tailscale policy and explicit authorization of IP-in-IP traffic.
- VirtualBox connectivity and stability, including behavior after host or VM restart.
- Hostname resolution and bidirectional node reachability.
- Kubernetes Service CIDR and firewall behavior.
- Internal DNS and the future resolution mechanism for `home.arpa`.
- Whether a `LoadBalancer` implementation is appropriate and reachable.
- Inter-node MTU, latency and packet behavior if troubleshooting shows degradation.

Observed values describe the current environment, not immutable requirements. Re-verify them before upgrades or topology changes.
