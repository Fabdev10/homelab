# Homelab GitOps

Repository for building a personal, documented, and reproducible Kubernetes homelab. The goal is to learn and apply GitOps and Infrastructure as Code with a setup suited to two machines and limited resources. This phase contains only the repository structure and documentation; it does not configure or install any components.

## Hardware Architecture

| Role | Hardware and operating system | Intended use |
|---|---|---|
| Control plane | Lenovo G50-70, Intel i5-4210U, 5.7 GB RAM, 465 GB HDD, Ubuntu 22.04.5 LTS, Wi-Fi | K3s control-plane node and Ansible management host |
| Worker | Lenovo host running Windows 11 and VirtualBox; Ubuntu Server 24.04.4 LTS VM, 8 GB RAM, 4 CPUs, 60 GB virtual disk, bridged networking over Intel AX211 Wi-Fi; Linux user `gitops` | K3s worker node |

The hardware and operating-system details above were provided for this project; IP addresses, actual connectivity, and operational details still need to be verified. High availability, a NAS, and a third node are out of scope.

## Architecture Diagram

```mermaid
flowchart TB
  Git["Git repository<br/>desired state"]
  Flux["FluxCD (planned)"]
  Git -->|desired state| Flux

  subgraph LAN["Home network — Wi-Fi (connectivity to verify)"]
    subgraph ControlHost["Control-plane laptop · Lenovo G50-70"]
      Ansible["Ansible runner"]
      CP["Ubuntu 22.04.5 LTS<br/>K3s control plane (planned)"]
    end

    subgraph WorkerHost["Worker host · Windows 11 + VirtualBox"]
      Host["Windows 11"]
      Worker["Ubuntu Server 24.04.4 LTS VM<br/>K3s worker (planned)"]
      Host --> Worker
    end

    Cilium["Cilium CNI (planned)"]
    CP <-->|cluster traffic over Wi-Fi| Worker
    Cilium -. provides pod networking .-> CP
    Cilium -. provides pod networking .-> Worker
    Ansible -. configures .-> CP
    Ansible -. configures over LAN .-> Worker
  end

  Flux -->|reconciles through Kubernetes API| CP
```

The diagram shows the intended design, not a deployed configuration. Node-to-node connectivity over Wi-Fi and the VirtualBox bridged adapter still need to be verified.

## Planned Stack

- K3s for Kubernetes, with Cilium as the CNI; bootstrap options must be defined and validated before implementation.
- Ansible for node provisioning and configuration.
- Terraform where it provides real value; it is not assumed to manage hardware or network resources without a suitable API.
- FluxCD for GitOps reconciliation.
- SOPS and age for secrets encrypted in the repository; private keys and plaintext values must not be committed.
- cert-manager, Gateway API, and an internal self-signed CA for certificates and internal routing.
- Tailscale for remote access, designed without publicly exposing services.
- Internal DNS under `home.arpa`.
- An existing blog app as the first application.

Versions, charts, images, and Kubernetes APIs are not pinned in this phase; they must be selected based on the official documentation current at implementation time.

## Goals and Architectural Decisions

- GitOps-first for Kubernetes resources, with node configuration kept separate from application manifests.
- A readable, relatively flat structure, separating the foundational platform (`platform/infra`) from operational components (`platform/ops`).
- Explicit Flux dependencies using `dependsOn`, following the roadmap below.
- CRDs and the resources that depend on them will be managed in separate stages to make initial bootstrap reliable.
- Decisions should remain understandable and proportionate to a single-control-plane cluster with limited resources.

## Limitations and Risks

- A single control plane is a single point of failure; this is not an HA cluster.
- The nodes communicate over Wi-Fi. Latency, packet loss, client/AP isolation, and VirtualBox bridge stability may affect the cluster.
- A `LoadBalancer` service cannot be assumed to be reachable on the home network: addressing, L2 advertisement, and Wi-Fi behavior must be verified before choosing a solution.
- The control plane has limited RAM and an HDD; workloads, logging, and observability must be sized carefully.
- Without a public domain, DNS and TLS are limited to the internal environment. The self-signed CA requires its root certificate to be distributed to and explicitly trusted by clients.
- Backups, recovery, power, and node reachability still need to be designed and verified.

## Repository Structure

- `ansible/`: inventory, playbooks, and roles for node management.
- `infra/terraform/`: any infrastructure that can be managed reproducibly through a provider or API.
- `kubernetes/clusters/home/flux-system/`: the cluster's GitOps entry point.
- `kubernetes/namespaces/`, `network-policies/`, `core/`, `secrets/`: cluster foundations and shared configuration.
- `kubernetes/platform/infra/` and `platform/ops/`: platform components separated by dependencies and responsibilities.
- `kubernetes/observability/` and `kubernetes/apps/blog-app/`: observability and the first application.
- `docs/`: network, device, and power documentation.

The `.gitkeep` placeholders keep empty directories in the repository; they are not operational configuration.

## Roadmap

1. Verify the home network, devices, power, and administrative access; update the `docs/` files.
2. Define node provisioning and the Ansible inventory without storing credentials in the repository.
3. Decide on and document K3s and Cilium bootstrap after verifying compatibility and official documentation.
4. Prepare Terraform only for resources that can actually be managed and are useful in this environment.
5. Install Flux and establish staged dependencies: `namespaces` → `network-policies` → `core` → `secrets` → `platform/infra` → `platform/ops` → `observability` → `apps` → optional future `llm`.
6. Separate CRD installation from creation of the resources that use those CRDs, and test a clean bootstrap.
7. Integrate `home.arpa` DNS, Gateway API, cert-manager, the internal CA, Tailscale, and the blog app as needed and after verifying versions.
8. Document backups, recovery, upgrades, and operational procedures.

Work through each phase in verifiable increments. This repository does not authorize software installation or system changes.
