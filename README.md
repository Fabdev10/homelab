# Homelab GitOps

Repository per costruire un'infrastruttura Kubernetes homelab personale, documentata e riproducibile. L'obiettivo è applicare Infrastructure as Code e GitOps mantenendo separati provisioning dei nodi e stato Kubernetes.

Questa fase contiene la struttura del repository e la documentazione; non configura né installa componenti nel cluster.

## Architettura reale

| Ruolo | Nodo | Sistema | Caratteristiche osservate |
|---|---|---|---|
| Control plane | `k8s-master` | Ubuntu Server 22.04.5 LTS | Lenovo G50-70; Kubernetes v1.30.14 installato tramite kubeadm; Calico v3.28.0 |
| Worker | `gitops-worker` | Ubuntu Server 24.04.5 LTS in VM VirtualBox | Kubernetes v1.30.14; runtime containerd |

Il cluster usa il presente Kubernetes basato su **kubeadm**. Calico è il CNI e usa IP-in-IP con `ipipMode: Always`. Il Pod CIDR è `10.244.0.0/16`. Tailscale collega le due macchine attraverso una rete overlay; la comunicazione tra i nodi deve consentire il protocollo IP-in-IP nella policy Tailscale.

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

FluxCD è installato e funzionante nel cluster ed è collegato al repository `Fabdev10/homelab`.

Il bootstrap GitOps è attivo tramite:

- `GitRepository/homelab`, che segue il branch `main`.
- `Kustomization/homelab`, che gestisce l'entry point GitOps.
- `Kustomization/network-policies`, dedicata alle NetworkPolicy.

La migrazione dal precedente repository `gitops-lab` è stata completata il 12 dicembre 2026. I vecchi riferimenti GitOps sono stati rimossi dopo aver protetto le risorse Flux esistenti. I controller Flux e le CRD sono stati conservati.

Le due Kustomization attuali utilizzano `prune: false`. Le modifiche future alla gestione delle risorse dovranno essere introdotte e verificate progressivamente.

## Stack previsto

- Kubernetes installato con kubeadm.
- Calico come CNI per networking dei Pod e routing IP-in-IP.
- Tailscale per connettività overlay tra i nodi.
- containerd come runtime del worker.
- FluxCD per la riconciliazione GitOps.
- Ansible per il provisioning dei nodi, mantenuto separato dai manifest Kubernetes.
- Terraform solo dove esiste un reale vantaggio e un provider/API utilizzabile.
- SOPS + age per i segreti cifrati nel repository; le identità age restano locali.
- cert-manager, Gateway API e una CA interna per certificati e routing interno.
- Vault ed External Secrets da valutare se coerenti con la struttura e la progressione del progetto.
- Observability con Grafana e gli strumenti scelti nella fase corrispondente.
- Applicazione blog come prima applicazione.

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
- `kubernetes/clusters/home/flux-system/`: entry point GitOps previsto.
- `kubernetes/namespaces/`, `network-policies/`, `core/`, `secrets/`: fondamenta del cluster.
- `kubernetes/platform/infra/` e `kubernetes/platform/ops/`: componenti separati per responsabilità e dipendenze.
- `kubernetes/observability/` e `kubernetes/apps/blog-app/`: osservability e prima applicazione.
- `docs/`: dispositivi, rete e alimentazione.

I placeholder `.gitkeep` conservano le directory vuote e non sono configurazione operativa.

## Roadmap GitOps

Procedere nella seguente progressione graduale:

1. **Namespaces** — base per isolamento organizzativo e prerequisito dei successivi componenti.
2. **Network Policies** — restrizioni da introdurre solo dopo aver definito il traffico richiesto da namespace e workload.
3. **Core services** — servizi condivisi necessari al cluster.
4. **Secrets con SOPS + age** — seguire namespace e servizi già stabilizzati; mantenere le chiavi private fuori dal repository.
5. **Platform infrastructure** — CRD e componenti infrastrutturali come cert-manager, CA interna e Gateway API.
6. **Platform operations** — componenti operativi da introdurre dopo le infrastrutture da cui dipendono; valutare Vault ed External Secrets solo se necessari e coerenti.
7. **Observability** — Grafana e strumenti correlati dopo l'esistenza dei servizi da monitorare.
8. **Applications** — applicazioni utente, a partire dal blog.

Dipendenze da verificare esplicitamente:

- Gateway API dipende dall'infrastruttura rete; cert-manager dipende dalle relative API e dalla validazione dei domini.
- Secrets deve precedere i componenti che consumano segreti, eccetto i segreti bootstrap gestiti separatamente.
- CRD e configurazioni delle relative risorse devono essere introdotte in fasi distinte.
- Observability dipende dai workload e dai canali di metriche/log effettivamente disponibili.
- Il blog è dipendente da networking, routing, certificati e configurazione dei segreti applicativi.

Migrazione GitOps completata il 12 dicembre 2026: il cluster utilizza ora `Fabdev10/homelab` come sorgente GitOps. I dettagli delle operazioni e delle verifiche sono registrati in `docs/DIARY.md`.

Ogni fase richiede output verificabili. Questo repository non autorizza installazioni software, cambiamenti di sistema o applicazione di manifest.
