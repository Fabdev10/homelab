# Homelab — Development Diary

Registro cronologico delle attività, delle decisioni architetturali, dei problemi incontrati e delle relative soluzioni.

**Periodo:** 2026 — aggiornato al 12 dicembre 2026  
**Repository:** `Fabdev10/homelab`  
**Branch:** `main`

---

## 1. Obiettivo e impostazione del progetto

Il progetto nasce con l'obiettivo di costruire un homelab Kubernetes personale, documentato e progressivamente automatizzato.

Gli obiettivi principali sono:

- Approfondire Kubernetes attraverso un'infrastruttura reale.
- Applicare Infrastructure as Code.
- Gestire la configurazione Kubernetes tramite GitOps.
- Separare il provisioning delle macchine dalla configurazione del cluster.
- Sperimentare strumenti DevOps e Platform Engineering.
- Documentare problemi, decisioni e procedure per rendere il progetto riproducibile.

Il progetto prende ispirazione da `yuriy-kovalchuk/Homelab`, con adattamenti per due nodi e risorse hardware limitate.

Una decisione importante è stata mantenere l'infrastruttura Kubernetes già funzionante con kubeadm e Calico, evitando una migrazione non necessaria a K3s e Cilium.

## 2. Preparazione delle macchine

### Control plane

Macchina fisica Lenovo G50-70:

- Ubuntu Server 22.04.5 LTS.
- Hostname `k8s-master`.
- Kubernetes installato tramite kubeadm.
- Ruolo control plane.

### Worker

Macchina virtuale VirtualBox:

- Ubuntu Server 24.04.x.
- Hostname `gitops-worker`.
- 4 CPU e 8 GB RAM nella configurazione documentata.
- Disco virtuale da 60 GB.
- Scheda di rete Bridged.
- OpenSSH installato.

La VM è ospitata su una macchina Windows 11.

### Problemi e considerazioni

La configurazione del worker ha richiesto la ricreazione della VM Ubuntu dopo aver perso l'accesso alla precedente installazione.

È stato necessario ripetere l'installazione di Ubuntu Server, configurare l'accesso SSH e verificare la connettività dalla macchina host.

La rete Bridged è stata scelta per consentire alla VM di partecipare alla rete locale come macchina separata.

**Nota:** la cronologia disponibile non contiene tutti i comandi dell'installazione iniziale di Ubuntu e della configurazione VirtualBox. Non vengono quindi riportati comandi ricostruiti a posteriori.

## 3. Kubernetes e networking

### Configurazione realizzata

- Kubernetes v1.30.14.
- kubeadm.
- Calico v3.28.0.
- Calico IP-in-IP con `ipipMode: Always`.
- Pod CIDR `10.244.0.0/16`.
- Tailscale per la connettività privata tra i nodi.
- containerd sul worker.

Tailscale e Calico svolgono ruoli differenti:

- Tailscale collega le macchine.
- Calico gestisce la rete dei Pod e il traffico tra i nodi.

### Problema: traffico Calico bloccato da Tailscale

Durante il troubleshooting è emerso che la connettività Tailscale tra le macchine funzionava, ma il traffico IP-in-IP necessario a Calico non veniva correttamente consentito.

La causa individuata era la policy ACL di Tailscale, che non autorizzava il protocollo IP-in-IP (protocollo IP 4) tra i nodi.

**Soluzione:**

Sono state aggiunte autorizzazioni esplicite nella policy Tailscale per consentire il traffico IP-in-IP tra master e worker in entrambe le direzioni.

Comandi di diagnostica utilizzati:

```bash
sudo tailscale status
sudo tailscale ping 100.71.19.121
sudo iptables -vnL cali-INPUT
```

Dopo la correzione, la comunicazione tra un Pod sul worker e CoreDNS sul master è stata verificata con ping 3/3.

**Risultato:** connettività tra i Pod ripristinata senza sostituire il CNI o modificare l'architettura Kubernetes.

## 4. Creazione del repository

È stato creato il repository GitHub:

`Fabdev10/homelab`

Il repository è stato inizialmente organizzato per separare:

- `ansible/`: inventory, playbook e ruoli.
- `infra/terraform/`: infrastruttura gestibile tramite Terraform.
- `kubernetes/`: manifest e configurazioni Kubernetes.
- `docs/`: documentazione tecnica.

Il repository locale è stato collegato al repository GitHub e configurato per lavorare sul branch `main`.

L'autenticazione SSH è stata configurata tramite chiave Ed25519.

Verifica:

```bash
ssh -T git@github.com
```

L'autenticazione è stata completata correttamente.

### Commit principali

| Commit | Descrizione |
|---|---|
| `6850c78` | Inizializzazione repository |
| `69729c1` | Diagramma architetturale README |
| `bac2784` | Allineamento architettura a kubeadm e Calico |
| `4fdc360` | Manifest iniziali bootstrap GitOps |
| `f7c702a` | Gestione NetworkPolicy tramite GitOps |

## 5. Prima installazione Flux e vecchio repository

Flux era già installato nel cluster prima del collegamento al nuovo repository.

Versioni installate:

| Componente | Versione |
|---|---|
| Flux | v2.3.0 |
| source-controller | v1.3.0 |
| kustomize-controller | v1.3.0 |
| helm-controller | v1.0.1 |
| notification-controller | v1.3.0 |

La configurazione iniziale utilizzava il repository `Fabdev10/gitops-lab`.

Erano presenti due GitRepository riferiti al vecchio progetto:

- `flux-system`, tramite SSH.
- `gitops-lab`, tramite HTTPS.

La vecchia Kustomization `flux-system` gestiva il percorso `./clusters/dev`.

## 6. Problema con la blog application

La precedente applicazione `blog-app`, gestita tramite HelmRelease nel namespace `dev`, presentava problemi durante il deploy.

Problemi rilevati:

- Pod in `ImagePullBackOff`.
- HelmRelease in stato `Unknown`.
- Errore `MissingRollbackTarget` durante il tentativo di upgrade.

È stata presa la decisione di dismettere l'applicazione per concentrarsi sulla struttura GitOps del nuovo repository.

Comando utilizzato:

```bash
kubectl delete helmrelease blog-app -n dev
```

Il controller Helm ha rimosso le risorse applicative associate.

È stato conservato il Secret `ghcr-secret`, insieme al namespace `dev`.

## 7. Migrazione al nuovo repository homelab

Il 12 dicembre 2026 è stata completata la migrazione della gestione GitOps dal vecchio repository al nuovo:

`https://github.com/Fabdev10/homelab.git`

### 7.1 Nuovo GitRepository

È stato creato il GitRepository `homelab` nel namespace `flux-system`, con branch `main`.

Configurazione:

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: homelab
  namespace: flux-system
spec:
  interval: 1m
  url: https://github.com/Fabdev10/homelab.git
  ref:
    branch: main
```

### 7.2 Nuova Kustomization principale

È stata creata la Kustomization `homelab`, che utilizza:

```yaml
path: ./kubernetes/clusters/home/flux-system
```

La riconciliazione è configurata con intervallo di 10 minuti e `prune: false`.

### 7.3 Separazione delle NetworkPolicy

È stata introdotta una Kustomization dedicata:

`network-policies`

Percorso:

```text
kubernetes/network-policies/
```

Policy gestite:

- `allow-egress`
- `allow-scraping`
- `allow-webhooks`

Le NetworkPolicy preesistenti erano inizialmente associate alla vecchia Kustomization. Per trasferirne la gestione, sono state rimosse le etichette di ownership precedenti e successivamente riconciliate dalla nuova Kustomization.

Verifica dell'ownership:

```bash
kubectl get networkpolicy -n flux-system \
  -o custom-columns=NAME:.metadata.name,OWNER:.metadata.labels.kustomize\\.toolkit\\.fluxcd\\.io/name
```

Le tre policy risultavano associate a `network-policies`.

### 7.4 Validazione dei manifest

Prima della riconciliazione sono state eseguite verifiche locali e lato API server:

```bash
kubectl kustomize kubernetes/clusters/home/flux-system

kubectl apply --dry-run=server -k kubernetes/clusters/home/flux-system
```

Le verifiche hanno avuto esito positivo.

## 8. Dismissione della vecchia configurazione GitOps

La vecchia Kustomization `flux-system` era stata sospesa e configurata con `prune: false`.

Prima della rimozione è stato verificato l'inventario:

```bash
kubectl get helmreleases,helmcharts,kustomizations -A -o yaml
```

Non risultavano HelmRelease o HelmChart attivi che richiedessero i vecchi repository.

### 8.1 Rimozione del GitRepository duplicato

È stato eliminato il riferimento HTTPS al vecchio repository:

```bash
kubectl delete gitrepository gitops-lab -n flux-system
```

### 8.2 Protezione dei componenti Flux

La vecchia Kustomization possedeva ancora le etichette:

```text
kustomize.toolkit.fluxcd.io/name
kustomize.toolkit.fluxcd.io/namespace
```

Le risorse principali erano:

- I quattro Deployment dei controller.
- I Service dei controller.
- I ServiceAccount dei controller.
- Tre ClusterRole.
- Due ClusterRoleBinding.
- La ResourceQuota `critical-pods-flux-system`.

Per evitare che la vecchia ownership interferisse con la dismissione, sono state rimosse le due etichette dalle risorse interessate.

Esempio per i Deployment:

```bash
kubectl label deployments -n flux-system \
  helm-controller kustomize-controller notification-controller source-controller \
  kustomize.toolkit.fluxcd.io/name- \
  kustomize.toolkit.fluxcd.io/namespace-
```

Le stesse operazioni sono state eseguite sulle altre risorse.

Durante alcuni comandi `kubectl label` sono comparsi errori `NotFound` perché erano stati passati nomi appartenenti a tipologie di risorse differenti. Le risorse effettivamente esistenti sono state aggiornate e verificate separatamente.

Le risorse non sono state eliminate: sono stati modificati esclusivamente i metadati di ownership.

Le CRD Flux e i namespace `flux-system` e `dev` sono stati conservati.

### 8.3 Rimozione della vecchia Kustomization

Dopo aver verificato:

- `suspend: true`;
- `prune: false`;
- controller ancora funzionanti;
- nuova configurazione GitOps Ready;

è stata eliminata la vecchia Kustomization:

```bash
flux delete kustomization flux-system -n flux-system
```

Con `prune: false`, la rimozione della Kustomization non ha comportato la cancellazione delle risorse del suo inventario.

### 8.4 Rimozione del vecchio GitRepository

Dopo la rimozione della Kustomization è stato eliminato anche il vecchio riferimento SSH:

```bash
kubectl delete gitrepository flux-system -n flux-system
```

Il vecchio progetto `gitops-lab` non è più collegato al cluster.

## 9. Verifica finale — 12 dicembre 2026

Sono stati eseguiti i seguenti controlli:

```bash
flux check

flux get kustomizations -n flux-system

kubectl get gitrepositories -n flux-system

kubectl get pods -n flux-system
```

Risultati:

- Flux installato e funzionante.
- Tutte le CRD presenti.
- Tutti e quattro i controller in stato `Running`, `1/1`.
- GitRepository `homelab` in stato Ready.
- Kustomization `homelab` in stato Ready.
- Kustomization `network-policies` in stato Ready.
- Nessun riferimento residuo al vecchio repository.

L'unica segnalazione è relativa alla CLI locale Flux v2.3.0, che suggerisce l'aggiornamento. I controlli dei componenti nel cluster sono comunque passati.

## 10. Stato attuale e prossime attività

Al 12 dicembre 2026 il progetto dispone di:

- Cluster kubeadm a due nodi.
- Calico come CNI.
- Tailscale per la connettività tra le macchine.
- Flux installato e funzionante.
- Repository `Fabdev10/homelab` come sorgente GitOps.
- Bootstrap GitOps funzionante.
- NetworkPolicy gestite attraverso una Kustomization dedicata.

Le prossime fasi previste sono:

1. Consolidare la struttura Terraform/Terragrunt.
2. Automatizzare il provisioning dei nodi con Ansible.
3. Organizzare namespaces e network policies.
4. Introdurre progressivamente i servizi core.
5. Gestire i segreti tramite SOPS + age.
6. Valutare cert-manager, Gateway API e gli altri componenti platform.
7. Integrare observability.
8. Introdurre nuovamente applicazioni utente, come il blog.

---

## 11. Storage locale con Local Path Provisioner — 13 dicembre 2026

### 11.1 Implementazione

È stato introdotto il [Rancher Local Path Provisioner](https://github.com/rancher/local-path-provisioner), versione `v0.0.38`, per fornire volumi persistenti locali ai workload Kubernetes.

L'installazione è gestita interamente tramite Flux e Kustomize, senza applicazione manuale dei manifest al cluster.

Struttura:

- `kubernetes/platform/infra/storage/local-path/upstream.yaml`: manifest upstream del componente.
- `kubernetes/platform/infra/storage/local-path/storageclass-patch.yaml`: personalizzazione della StorageClass.
- `kubernetes/platform/infra/storage/local-path/configmap-patch.yaml`: configurazione dei percorsi locali.
- `kubernetes/platform/infra/storage/local-path/kustomization.yaml`: composizione dei manifest.
- `kubernetes/platform/infra/kustomization.yaml`: entry point della platform infrastructure.

### 11.2 Configurazione dello storage

È stata configurata la StorageClass `local-path` con:

- Provisioner: `rancher.io/local-path`.
- `volumeBindingMode: WaitForFirstConsumer`.
- `reclaimPolicy: Retain`.
- `allowedTopologies` limitata al nodo `gitops-worker`.

Il percorso utilizzato sul worker è:

`/opt/local-path-provisioner`

Il nodo `k8s-master` è esplicitamente escluso dalla configurazione `nodePathMap`, con `paths: []`.

Questa configurazione evita che i volumi vengano creati sul control plane e concentra lo storage locale sul worker.

### 11.3 Gestione tramite Flux

È stata introdotta la Kustomization Flux `platform-infra`, che riconcilia il percorso:

`./kubernetes/platform/infra`

La configurazione è stata verificata con:

- GitRepository `homelab` in stato Ready.
- Kustomization `platform-infra` in stato Ready.
- Deployment `local-path-provisioner` in esecuzione.

La configurazione utilizza `prune: false`, coerentemente con la strategia conservativa adottata nel progetto.

### 11.4 Test funzionale

È stato aggiunto un test GitOps nel percorso:

`kubernetes/tests/storage/local-path/`

Il test comprende:

- PVC `local-path-test-pvc`, con richiesta di 1 GiB.
- Pod `local-path-test`, basato su BusyBox.
- Scrittura di un file nella directory montata dal volume.

Il test è stato riconciliato tramite la Kustomization Flux `storage-test`.

Risultati verificati:

- PVC in stato `Bound`.
- PV dinamico creato correttamente.
- Pod in stato `Running`.
- Pod schedulato su `gitops-worker`.
- File `test.txt` scritto e letto correttamente dal Pod.
- Stesso file leggibile direttamente dal filesystem del worker.

Il PV generato presenta:

- `hostPath` sul filesystem del worker.
- Node affinity verso `gitops-worker`.
- `persistentVolumeReclaimPolicy: Retain`.

Il test ha quindi verificato l'intero percorso: richiesta PVC, provisioning dinamico, mount nel Pod e persistenza effettiva sul nodo.

### 11.5 Limitazioni e considerazioni

Lo storage è locale al worker e non è replicato sugli altri nodi.

La policy `Retain` conserva il PV e i dati quando viene eliminato il PVC, ma non costituisce un sistema di backup. La successiva gestione dei PV in stato `Released` richiede un intervento amministrativo.

Il provisioning upstream crea le directory con permessi `0777`. Questa impostazione è accettabile per il test iniziale, ma dovrà essere rivalutata prima di utilizzare lo storage per dati importanti.

La capacità dichiarata nel PVC rappresenta la richiesta Kubernetes e non garantisce, da sola, un limite fisico di spazio sul filesystem.

### 11.6 Commit

Le modifiche sono state registrate nei seguenti commit:

- `dacc7fe` — `feat: add local path provisioner via Flux`
- `645186c` — `test: add local path storage validation`

Entrambi sono stati pubblicati sul branch `main` del repository `Fabdev10/homelab`.

### 11.7 Cleanup del test e verifica della reclaim policy

Dopo aver verificato il funzionamento del Local Path Provisioner, è stata eseguita la rimozione controllata delle risorse temporanee tramite Flux.

Procedura:
- Sospensione temporanea della Kustomization `storage-test`.
- Modifica della Kustomization: `prune: true` e percorso spostato su una directory contenente una Kustomization vuota.
- Pubblicazione delle modifiche su Git.
- Riattivazione e riconciliazione di `storage-test`.

Risultato:
- Pod `local-path-test` eliminato.
- PVC `local-path-test-pvc` eliminato.
- PV `pvc-0ed8a816-2eba-489a-8597-df2d3f20405c` passato a `Released`.
- Directory e file sul worker conservati.
- Contenuto di `test.txt` verificato direttamente sul filesystem del worker.
- Tutte le Kustomization Flux risultano `Ready`.

La verifica conferma il comportamento atteso della reclaim policy `Retain`: l'eliminazione del PVC non comporta la cancellazione automatica dei dati locali.

Il PV e la directory sul worker sono stati deliberatamente conservati. La loro eventuale rimozione sarà una successiva operazione amministrativa.

## 12. HashiCorp Vault ed External Secrets Operator — 14-16 dicembre 2026

### 12.1 Obiettivo

Introduzione di HashiCorp Vault come sistema centralizzato per la gestione dei segreti del cluster Kubernetes e di External Secrets Operator (ESO) per sincronizzare i valori da Vault verso Kubernetes Secret.

L'intera configurazione è gestita tramite Git e Flux CD, evitando l'inserimento di credenziali nei manifest versionati.

### 12.2 Installazione e storage di Vault

Vault è stato installato tramite HelmRelease gestita da Flux.

Configurazione realizzata:
- Chart Helm Vault `0.32.0`.
- Versione applicativa Vault `1.21.2`.
- Deployment standalone con una replica.
- Backend di persistenza `file`.
- PVC da 5 GiB tramite StorageClass `local-path`.
- Pod `vault-0` schedulato su `gitops-worker`.

Lo storage è locale al worker e non replicato.

### 12.3 Configurazione TLS

È stata configurata una PKI interna tramite cert-manager:

- Issuer self-signed `vault-selfsigned`.
- CA `vault-ca`, con relativo Secret.
- CA Issuer `vault-ca`.
- Certificato server `vault-server`, con Secret `vault-server-tls`.

Il certificato server include i SAN necessari alla comunicazione interna Kubernetes:
- `vault`
- `vault.vault`
- `vault.vault.svc`
- `vault.vault.svc.cluster.local`

La Kustomization Flux `vault-tls` gestisce le risorse e verifica la disponibilità del certificato server.

### 12.4 Inizializzazione e sicurezza

Vault è stato inizializzato con:
- Seal Type: Shamir.
- Cinque chiavi di unseal.
- Soglia di tre chiavi.

Le chiavi di unseal e il token amministrativo sono stati conservati in Bitwarden, senza inserirli nel repository Git.

Vault utilizza attualmente il seal Shamir: dopo un riavvio è necessario effettuare manualmente l'unseal utilizzando il numero di chiavi richiesto.

### 12.5 KV v2, policy e Kubernetes Auth

È stato abilitato il secrets engine KV v2 sul percorso `secret/`.

È stata creata la policy `homelab-readonly`, con permessi:
- `read` su `secret/data/homelab/*`.
- `read` e `list` su `secret/metadata/homelab/*`.

È stata abilitata l'autenticazione Kubernetes sul mount `kubernetes/`.

È stato configurato il ruolo `external-secrets-role` con:
- ServiceAccount autorizzato: `external-secrets`.
- Namespace autorizzato: `external-secrets`.
- Policy: `homelab-readonly`.
- Audience: `vault`.
- TTL: 1 ora.

La configurazione è stata verificata tramite la lettura del ruolo e il test delle capability sulla risorsa di prova.

### 12.6 Installazione di External Secrets Operator

ESO è stato installato tramite HelmRelease gestita da Flux.

Configurazione:
- Helm chart `external-secrets` versione `2.15.0`.
- CRD installate tramite Helm.
- Controller, cert-controller e webhook verificati in stato `Running` e `Ready`.

### 12.7 Trust della CA e SecretStore

Per consentire a ESO di verificare il certificato TLS di Vault, è stata creata una ConfigMap `vault-ca` nel namespace `external-secrets`, contenente esclusivamente il certificato pubblico `ca.crt`.

La configurazione è gestita tramite la Kustomization Flux `external-secrets`.

È stato creato il SecretStore `vault-backend`, con:
- Endpoint `https://vault.vault.svc:8200`.
- KV v2 sul percorso `secret`.
- CA fornita dalla ConfigMap `vault-ca`.
- Autenticazione Kubernetes tramite il ServiceAccount `external-secrets`.

### 12.8 Problema di autenticazione JWT e soluzione

Durante la prima riconciliazione, il SecretStore risultava `InvalidProviderConfig`.

La prima causa individuata era Vault sigillato (`Vault is sealed`, HTTP 503). Vault è stato sbloccato utilizzando tre chiavi Shamir distinte.

Dopo l'unseal è emerso un secondo errore:

`invalid audience (aud) claim: audience claim does not match any expected audience` (HTTP 403).

La diagnosi ha individuato una mancata corrispondenza tra l'audience del token Kubernetes richiesto da ESO e quella configurata nel ruolo Vault.

È stato verificato lo schema CRD tramite `kubectl explain` e aggiunto al manifest `secretstore.yaml` il campo:

```yaml
serviceAccountRef:
  name: external-secrets
  audiences:
    - vault
```

La modifica è stata pubblicata tramite Git e applicata da Flux.

Verifica finale:

- SecretStore `vault-backend`: `Valid`.
- READY: `True`.
- CAPABILITIES: `ReadWrite`.

### 12.9 Test effettivo con ExternalSecret

Per verificare il flusso completo è stato utilizzato un segreto di prova già presente in Vault:

`secret/homelab/test`

Il segreto contiene le proprietà `username` e `password`.

È stata creata la risorsa `ExternalSecret`:
- Nome: `vault-test`.
- Namespace: `external-secrets`.
- SecretStore: `vault-backend`.
- Refresh interval: 1 ora.
- Kubernetes Secret di destinazione: `vault-test-secret`.

La risorsa è stata aggiunta alla Kustomization e distribuita tramite Flux.

Risultato verificato:

- ExternalSecret `vault-test`: `SecretSynced`.
- READY: `True`.
- Kubernetes Secret `vault-test-secret` creato correttamente.
- Chiave `username` presente (4 byte).
- Chiave `password` presente (8 byte).

Il test conferma il funzionamento dell'intero flusso Vault → ESO → Kubernetes Secret, senza esporre i valori delle credenziali nei manifest Git.

### 12.10 Commit

Modifiche pubblicate sul branch `main` del repository `Fabdev10/homelab`:

- `4f743ea` — `feat: configure Vault CA trust for External Secrets`
- `423fba1` — `feat: configure Vault SecretStore for ESO`
- `f60f3e9` — `fix: set Vault audience for ESO authentication`
- `3ec0b54` — `feat: add Vault ExternalSecret test`

### 12.11 Stato e attività successive

Stato verificato al 16 dicembre 2026:

- Vault installato e operativo.
- TLS interno funzionante.
- KV v2 configurato.
- Kubernetes Auth funzionante.
- ESO installato e operativo.
- SecretStore valido.
- ExternalSecret sincronizzato correttamente.
- Flusso completo di recupero e sincronizzazione dei segreti verificato.

Attività successive:
- Valutare una soluzione di auto-unseal per evitare l'intervento manuale dopo i riavvii.
- Valutare la gestione di ulteriori segreti applicativi tramite ExternalSecret.
- Definire backup e ripristino dei dati persistenti di Vault.
- Rimuovere il segreto di prova e le risorse temporanee quando non saranno più necessarie.


## Nota sulla cronologia

Questo diario riporta le attività ricostruibili dalle sessioni di lavoro e dagli output del cluster.

Non tutti i comandi della preparazione iniziale delle macchine e dell'installazione Kubernetes sono disponibili nella cronologia. Per questo motivo non vengono inventate procedure o comandi non verificati.

Il documento dovrà essere aggiornato durante le successive fasi del progetto, registrando per ogni problema:

- Sintomo osservato.
- Diagnosi.
- Tentativi effettuati.
- Soluzione adottata.
- Comandi utilizzati.
- Verifica del risultato.

Il diario documenta ciò che è stato realmente fatto, distinguendolo da ciò che è ancora pianificato.
