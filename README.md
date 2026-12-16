# Homelab GitOps

Repository per costruire e gestire progressivamente un'infrastruttura Kubernetes homelab personale, documentata e riproducibile.

L'obiettivo è applicare i principi di Infrastructure as Code e GitOps, mantenendo separati il provisioning delle macchine e la gestione dello stato Kubernetes.

Il cluster è basato su kubeadm. FluxCD riconcilia il repository Git e gestisce già diverse componenti infrastrutturali e operative. Le attività non ancora implementate o consolidate sono indicate separatamente.

## Architettura attuale

| Ruolo | Nodo | Sistema | Caratteristiche |
|---|---|---|---|
| Control plane | `k8s-master` | Ubuntu Server 22.04.5 LTS | Lenovo G50-70, Kubernetes v1.30.14 tramite kubeadm, Calico v3.28.0 |
| Worker | `gitops-worker` | Ubuntu Server 24.04.5 LTS in VM VirtualBox | Kubernetes v1.30.14, containerd |

Il cluster utilizza:

- Kubernetes installato tramite kubeadm.
- Calico v3.28.0 come CNI, con IP-in-IP (`ipipMode: Always`).
- Pod CIDR `10.244.0.0/16`.
- Tailscale per la connettività overlay tra le macchine.
- containerd come container runtime.

La comunicazione tra i nodi deve consentire il traffico IP-in-IP richiesto da Calico attraverso la rete Tailscale.

Questi dati descrivono lo stato osservato dell'infrastruttura e non costituiscono requisiti immutabili per le future evoluzioni.

## Schema architetturale

```mermaid
flowchart TB
    Git["GitHub<br/>Fabdev10/homelab"]
    Flux["FluxCD<br/>GitOps controllers"]
    API["Kubernetes API Server"]

    subgraph Cluster["Cluster Kubernetes"]
        subgraph CP["k8s-master"]
            Kubeadm["kubeadm control plane"]
            CalicoCP["Calico"]
        end

        subgraph Worker["gitops-worker"]
            Runtime["containerd"]
            CalicoW["Calico"]
            Storage["Local Path Provisioner"]
        end

        Cert["cert-manager<br/>CA interna e certificati"]
        Vault["HashiCorp Vault"]
        ESO["External Secrets Operator"]
    end

    Tailscale["Tailscale overlay"]

    Git -->|"GitRepository"| Flux
    Flux -->|"reconciliation"| API
    API --> Kubeadm
    API --> Cert
    API --> Vault
    API --> ESO
    CP <-->|"connettività tra nodi"| Tailscale
    Tailscale <-->|"connettività tra nodi"| Worker
    CalicoCP -.-> Kubeadm
    CalicoW -.-> Runtime
    Storage --> Worker
    ESO -->|"legge i segreti"| Vault
```

Tailscale fornisce la connettività overlay tra le macchine; Calico gestisce il networking dei Pod e il routing tra i nodi.

Non devono essere inseriti nel repository indirizzi personali, token, chiavi private o altri dati sensibili.

## Stato GitOps e Flux

Il repository attivo è `Fabdev10/homelab`, sul branch `main`.

La configurazione Flux si trova in:

`kubernetes/clusters/home/flux-system/`

L'entry point principale è `Kustomization/homelab`.

Le Kustomization attualmente presenti nel cluster sono:

| Kustomization | Responsabilità |
|---|---|
| `homelab` | Entry point GitOps |
| `namespaces` | Namespace del cluster |
| `network-policies` | NetworkPolicy |
| `platform-infra` | Infrastruttura della piattaforma |
| `storage-test` | Test dello storage |
| `vault-tls` | Certificati e TLS di Vault |
| `external-secrets` | Configurazione operativa di External Secrets |

Al controllo del 16 dicembre 2026, tutte e sette risultavano `READY=True`.

Questo stato conferma la riconciliazione delle rispettive configurazioni da parte di Flux, ma non sostituisce i test funzionali dei singoli componenti.

Le Kustomization utilizzano `prune: false` per ridurre il rischio di eliminazioni automatiche accidentali. Le modifiche future alla gestione delle risorse devono essere introdotte e verificate progressivamente.

## Componenti operativi

### Networking

- Kubernetes v1.30.14.
- Calico v3.28.0.
- CoreDNS.
- Tailscale per la connettività tra i nodi.

La NetworkPolicy attualmente presente nel repository riguarda `flux-system`. Le policy per gli altri namespace e workload dovranno essere definite progressivamente.

### Storage

È installato Rancher Local Path Provisioner `v0.0.38`.

La configurazione si trova in:

`kubernetes/platform/infra/storage/local-path/`

La StorageClass `local-path` utilizza:

- `WaitForFirstConsumer` come volume binding mode.
- `Retain` come reclaim policy.
- Provisioning limitato al nodo `gitops-worker`.

Il test funzionale con PVC e Pod BusyBox è stato completato: il volume è stato montato, utilizzato per scrivere un file e verificato anche direttamente sul filesystem del worker.

I manifest dei test si trovano in:

`kubernetes/tests/storage/local-path/`

Lo storage è locale al worker: non offre replica né protezione automatica dalla perdita della macchina o del disco.

### cert-manager e TLS

cert-manager è installato e operativo nel cluster.

Viene utilizzato per gestire una CA interna e i certificati TLS di Vault.

I manifest relativi alla configurazione TLS sono in:

`kubernetes/platform/infra/vault/tls/`

La configurazione comprende:

- Issuer self-signed iniziale.
- Certificato CA interno.
- CA Issuer.
- Certificato server di Vault.
- Secret TLS utilizzato dal servizio Vault.

Il certificato server comprende i nomi DNS interni necessari alla comunicazione tra i componenti del cluster.

### HashiCorp Vault

Vault è installato tramite Helm e gestito da Flux.

Manifest e configurazione Helm:

`kubernetes/platform/infra/vault/`

Configurazione TLS:

`kubernetes/platform/infra/vault/tls/`

Stato e caratteristiche:

- Helm chart `0.32.0`.
- Applicazione Vault `1.21.2`.
- Deployment standalone con una replica.
- Backend `file`.
- PVC da 5 GiB tramite `local-path`.
- KV Secrets Engine versione 2, montato su `secret/`.
- Kubernetes Auth abilitato.
- Policy dedicata alla lettura dei segreti homelab.

Vault utilizza il provisioning locale sul worker. Il processo di unseal è manuale dopo un riavvio del servizio o del cluster.

Le chiavi di unseal e il token amministrativo devono rimanere fuori dal repository, conservati in un sistema sicuro.

Backup, recovery e auto-unseal non sono ancora stati consolidati e verificati.

### External Secrets Operator

External Secrets Operator è installato tramite Helm e gestito da Flux.

Installazione:

`kubernetes/platform/infra/external-secrets/`

Configurazione operativa:

`kubernetes/platform/ops/external-secrets/`

Lo stack comprende:

- External Secrets Operator.
- SecretStore `vault-backend`.
- Autenticazione Kubernetes verso Vault.
- CA interna utilizzata per verificare il certificato TLS di Vault.
- Policy Vault `homelab-readonly`.
- Audience Kubernetes `vault`.

È stato completato un test end-to-end:

1. Creazione di un segreto di prova nel KV di Vault.
2. Autenticazione dell'External Secrets Operator tramite Kubernetes Auth.
3. Lettura del segreto da Vault.
4. Sincronizzazione dei dati in un Secret Kubernetes tramite ExternalSecret.

Il SecretStore risulta `Ready=True` e l'ExternalSecret di test `Ready=True`, con sincronizzazione completata.

Il test è ancora presente nel repository e dovrà essere rimosso o trasformato in una verifica permanente quando sarà definita la strategia di gestione dei test.

## Struttura del repository

```text
.
├── ansible/
├── infra/
│   └── terraform/
├── kubernetes/
│   ├── apps/
│   │   └── blog-app/
│   ├── clusters/
│   │   └── home/
│   │       └── flux-system/
│   ├── core/
│   ├── namespaces/
│   ├── network-policies/
│   ├── observability/
│   ├── platform/
│   │   ├── infra/
│   │   │   ├── external-secrets/
│   │   │   ├── storage/
│   │   │   └── vault/
│   │   └── ops/
│   │       ├── external-secrets/
│   │       └── vault-config/
│   ├── secrets/
│   └── tests/
│       └── storage/
└── docs/
```

Le directory `ansible/`, `infra/terraform/` e alcune directory applicative e operative rappresentano aree previste per lo sviluppo progressivo del progetto.

I file `.gitkeep` mantengono nel repository le directory ancora vuote e non costituiscono configurazione operativa.

## Obiettivi e decisioni architetturali

- Gestire Kubernetes tramite Infrastructure as Code e GitOps.
- Separare il provisioning dei nodi dai manifest Kubernetes.
- Mantenere una struttura leggibile, distinguendo `platform/infra` da `platform/ops`.
- Esplicitare le dipendenze tra le Kustomization Flux tramite `dependsOn`.
- Separare l'installazione dei CRD dalle risorse che li utilizzano.
- Procedere per piccoli incrementi verificabili.
- Considerare le risorse hardware effettivamente disponibili prima di introdurre nuovi servizi.
- Verificare versioni di componenti, chart e API prima di ogni aggiornamento.

## Limitazioni e rischi

- Il cluster dispone di un singolo control plane, quindi non è altamente disponibile.
- Il worker dipende dalla macchina Windows 11 host e da VirtualBox.
- La stabilità del worker dipende anche dalla disponibilità e dalla connettività della macchina host.
- Il control plane dispone di risorse limitate e di un HDD.
- Storage locale e Vault non dispongono ancora di una strategia di backup e recovery verificata.
- Vault richiede attualmente unseal manuale.
- Tailscale deve consentire il traffico IP-in-IP richiesto da Calico.
- Senza dominio pubblico, DNS e TLS sono destinati principalmente all'utilizzo interno.
- Logging, metriche e workload devono essere dimensionati con attenzione.

## Roadmap

### Completato

1. **Bootstrap GitOps** — Flux collegato al repository `Fabdev10/homelab`.
2. **Namespaces** — configurazione e gestione iniziale degli namespace tramite Flux.
3. **Network Policies** — bootstrap della Kustomization dedicata e prima policy.
4. **Storage** — installazione del Local Path Provisioner e configurazione della StorageClass.
5. **Storage test** — test funzionale completato e verificato.
6. **cert-manager e TLS** — CA interna e certificati TLS per Vault.
7. **Vault** — installazione, storage persistente, KV v2, Kubernetes Auth e policy.
8. **External Secrets Operator** — installazione e integrazione con Vault.
9. **Test end-to-end dei segreti** — sincronizzazione verificata da Vault a Kubernetes Secret.

### Da consolidare

1. Definire e verificare backup e recovery dello storage locale e di Vault.
2. Valutare una soluzione di auto-unseal per Vault.
3. Rimuovere o riorganizzare i manifest e le risorse temporanee dei test.
4. Ampliare e verificare le NetworkPolicy per i futuri workload.
5. Documentare procedure di manutenzione, ripristino e aggiornamento.

### Prossime fasi

1. **SOPS + age** — gestione dei segreti cifrati nel repository, mantenendo le chiavi private fuori da Git.
2. **Kyverno** — valutazione di policy e controlli di sicurezza sul cluster.
3. **Observability** — Grafana e strumenti correlati, valutando Loki, Mimir e Tempo in base alle risorse disponibili.
4. **Applications** — prima applicazione utente, a partire dal blog.
5. **Gateway API** — valutazione di un'implementazione compatibile e del routing interno.
6. **Automazione dei nodi** — consolidamento di Ansible e valutazione di Terraform/Terragrunt dove esiste un vantaggio concreto.

## Dipendenze e criteri di implementazione

- Le risorse che utilizzano CRD devono essere introdotte dopo che i relativi CRD sono disponibili.
- I segreti devono essere disponibili prima dei workload che li consumano, salvo quelli necessari al bootstrap.
- Gateway API richiede un'implementazione compatibile e una configurazione di rete verificata.
- Observability deve essere dimensionata in funzione delle risorse hardware e dei workload effettivi.
- Le applicazioni dipendono da networking, routing, certificati e gestione dei segreti.
- Prima di utilizzare storage locale per dati importanti occorre definire una strategia di backup e recovery.

Ogni fase deve produrre risultati verificabili e documentati. Le modifiche all'infrastruttura Kubernetes devono essere introdotte tramite Git e riconciliate da Flux, mantenendo separate le attività di provisioning dei nodi.
