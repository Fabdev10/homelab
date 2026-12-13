# Homelab GitOps

Repository per costruire un'infrastruttura Kubernetes homelab personale, documentata e riproducibile. L'obiettivo è applicare Infrastructure as Code e GitOps mantenendo separati provisioning dei nodi e stato Kubernetes.

Il repository descrive e gestisce progressivamente l'infrastruttura Kubernetes tramite Infrastructure as Code e GitOps. Flux riconcilia già alcune componenti del cluster; le attività non ancora implementate sono indicate come pianificate.

## Architettura reale

| Ruolo | Nodo | Sistema | Caratteristiche osservate |
|---|---|---|---|
| Control plane | `k8s-master` | Ubuntu Server 22.04.5 LTS | Lenovo G50-70; Kubernetes v1.30.14 installato tramite kubeadm; Calico v3.28.0 |
| Worker | `gitops-worker` | Ubuntu Server 24.04.5 LTS in VM VirtualBox | Kubernetes v1.30.14; runtime containerd |

Il cluster usa Kubernetes basato su **kubeadm**. Calico è il CNI e usa IP-in-IP con `ipipMode: Always`. Il Pod CIDR è `10.244.0.0/16`. Tailscale collega le due macchine attraverso una rete overlay; la comunicazione tra i nodi deve consentire il protocollo IP-in-IP nella policy Tailscale.

Questi dati descrivono lo stato osservato. Non costituiscono automaticamente requisiti da mantenere immutabili o versioni da aggiornare in modo indiscriminato.

## Schema architetturale

```mermaid
flowchart TB
  Git["Repository Git<br/>stato desiderato"]
  Flux["FluxCD<br/>già installato nel cluster"]
  Old["Vecchio repo gitops-lab (dismesso)"]
  New["Repository Fabdev10/homelab (attivo)"]

  subgraph Machines["Macchine dell'homelab"]
    subgraph Master["k8s-master"]
      Kubeadm["kubeadm control plane"]
      CalicoM["Calico CNI"]
    end

    subgraph Worker["gitops-worker"]
      Containerd["containerd"]
      CalicoW["Calico CNI"]
    end
  end

  Tailscale["Rete Tailscale tra i nodi"]
  Old -. collegamento dismesso .-> Flux
  New -->|sorgente GitOps attuale| Flux
  Flux -->|reconciliation| Kubeadm
  Kubeadm <-->|IP-in-IP su rete Tailscale| Worker
  Master --- Tailscale
  Worker --- Tailscale
  CalicoM -. pod networking .-> Kubeadm
  CalicoW -. pod networking .-> Containerd
```

Tailscale fornisce connettività overlay tra le macchine; Calico gestisce il networking dei Pod e il routing tra i nodi. Non devono essere documentati indirizzi personali, IP privati, token, chiavi o altri dati sensibili.

## Stato Flux e GitOps

Il bootstrap GitOps è attivo tramite:

- `GitRepository/homelab`, che segue il branch `main`.
- `Kustomization/homelab`, entry point GitOps.
- `Kustomization/network-policies`, dedicata alle NetworkPolicy.
- `Kustomization/platform-infra`, dedicata all'infrastruttura della piattaforma.
- `Kustomization/storage-test`, dedicata ai test dello storage.

Tra i componenti già gestiti tramite Flux è presente Rancher Local Path Provisioner `v0.0.38`.

La StorageClass `local-path` utilizza `WaitForFirstConsumer`, `Retain` e limita il provisioning al nodo `gitops-worker`. Il test funzionale con PVC e Pod BusyBox è stato completato: il volume è stato montato, utilizzato per scrivere un file e verificato anche direttamente sul filesystem del worker.

I dettagli dell'implementazione e dei test sono riportati in `docs/DIARY.md`.

La migrazione dal precedente repository `gitops-lab` è stata completata il 12 dicembre 2026. I vecchi riferimenti GitOps sono stati rimossi dopo aver protetto le risorse Flux esistenti. I controller Flux e le CRD sono stati conservati.

Le Kustomization utilizzano `prune: false` per evitare eliminazioni automatiche accidentali. Le modifiche future alla gestione delle risorse dovranno essere introdotte e verificate progressivamente.


## Stack e stato di implementazione

### Componenti già presenti

- Kubernetes v1.30.14 installato tramite kubeadm.
- Calico v3.28.0 come CNI, con networking IP-in-IP.
- Tailscale per la connettività overlay tra i nodi.
- containerd come runtime.
- FluxCD per la riconciliazione GitOps.
- Rancher Local Path Provisioner v0.0.38 per lo storage persistente locale del worker.

### Componenti pianificati o da valutare

- Ansible per automatizzare il provisioning dei nodi.
- Terraform/Terragrunt dove esiste un reale vantaggio e un provider/API utilizzabile.
- SOPS + age per i segreti cifrati nel repository.
- cert-manager, Gateway API e CA interna per certificati e routing.
- Vault ed External Secrets, da valutare in base alle necessità.
- Observability con Grafana e strumenti correlati.
- Applicazioni utente, a partire dal blog.

## Obiettivi e decisioni

- Gestire la configurazione Kubernetes con Infrastructure as Code e GitOps.
- Separare il provisioning dei nodi dai manifest applicati al cluster.
- Usare una struttura leggibile, separando `platform/infra` da `platform/ops`.
- Esplicitare le dipendenze di Flux con `dependsOn`.
- Installare i CRD separatamente dalle risorse che li utilizzano.
- Procedere per piccoli incrementi verificabili e proporzionati a un singolo control plane.
- Trattare versioni di componenti, chart e API come informazioni da verificare al momento dell'implementazione.

## Limitazioni e rischi

- Un singolo control plane è un punto unico di guasto.
- Il worker dipende dalla macchina Windows 11 host e da VirtualBox.
- Il worker è esposto indirettamente alla connettività, alla sospensione e alla stabilità della macchina host.
- Il control plane ha risorse limitate e un HDD; osservability, log e workload devono essere dimensionati con attenzione.
- Tailscale deve consentire il traffico IP-in-IP richiesto da Calico.
- Senza dominio pubblico, DNS e TLS resteranno principalmente interni.
- Backup, recovery, alimentazione e procedure di upgrade restano da verificare e documentare.

## Struttura del repository

- `ansible/`: inventory, playbook e ruoli per il provisioning dei nodi.
- `infra/terraform/`: infrastruttura gestibile con provider o API.
- `kubernetes/clusters/home/flux-system/`: entry point GitOps e definizione delle Kustomization Flux.
- `kubernetes/network-policies/`: policy di rete.
- `kubernetes/platform/infra/`: componenti infrastrutturali, incluso Local Path Provisioner.
- `kubernetes/platform/ops/`: componenti operativi.
- `kubernetes/tests/`: manifest per test funzionali dei componenti del cluster.
- `kubernetes/namespaces/`, `core/`, `secrets/`: fondamenta e servizi condivisi.
- `kubernetes/observability/`: strumenti di monitoraggio.
- `kubernetes/apps/blog-app/`: prima applicazione prevista.
- `docs/`: documentazione dell'hardware, rete, alimentazione e diario delle attività.

I placeholder `.gitkeep` conservano le directory vuote e non sono configurazione operativa.

## Roadmap GitOps

Le attività sono organizzate in base allo stato effettivo del progetto.

### Completato

1. **Bootstrap GitOps** — Flux collegato al repository `Fabdev10/homelab`.
2. **Bootstrap Network Policies** — Kustomization dedicata e gestione GitOps iniziale delle NetworkPolicy. Le policy per i futuri workload saranno definite progressivamente.
3. **Platform infrastructure – Local Path Provisioner** — provisioning dinamico di volumi locali sul worker.
4. **Test storage** — test funzionale completato e verificato. I manifest di test e le relative risorse Kubernetes sono attualmente mantenuti nel repository e riconciliati da Flux tramite `storage-test`.

### Prossime fasi

1. **Namespaces** — organizzazione e isolamento dei workload.
2. **Core services** — servizi condivisi necessari al cluster.
3. **Secrets con SOPS + age** — gestione dei segreti cifrati, mantenendo le chiavi private fuori dal repository.
4. **Platform infrastructure** — valutazione e introduzione di cert-manager, CA interna e Gateway API.
5. **Platform operations** — valutazione di Vault ed External Secrets in base alle dipendenze reali.
6. **Observability** — Grafana e strumenti correlati, dimensionati sulle risorse disponibili.
7. **Applications** — prima applicazione utente, a partire dal blog.
8. **Automazione dei nodi** — consolidamento Terraform/Terragrunt e Ansible.

### Dipendenze e criteri

- Gateway API richiede un'implementazione compatibile e un'infrastruttura di rete verificata.
- cert-manager deve essere introdotto dopo aver definito le relative API e la strategia di certificazione.
- I segreti devono essere disponibili prima dei workload che li consumano, salvo quelli necessari al bootstrap.
- CRD e risorse che le utilizzano devono essere introdotte in fasi distinte.
- Observability dipende dai workload e dai canali di metriche e log effettivamente disponibili.
- Il blog dipende da networking, routing, certificati e configurazione dei segreti applicativi.
- Lo storage locale non offre replica né backup: prima di ospitare dati importanti occorre definire una strategia di backup e recovery.

Ogni fase richiede output verificabili. Le modifiche all'infrastruttura devono essere introdotte tramite Git e riconciliate da Flux, mantenendo separate le attività di provisioning dei nodi.
