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

### 12.12 Kubelet Serving TLS Bootstrap

È stata configurata l'emissione automatica dei certificati TLS per i kubelet di entrambi i nodi Kubernetes.

Configurazione applicata in `/var/lib/kubelet/config.yaml` su `k8s-master` e `gitops-worker`:

```yaml
rotateCertificates: true
serverTLSBootstrap: true
```

Dopo il riavvio del servizio kubelet, sono state generate le CSR di tipo `kubelet-serving`.

Le richieste sono state verificate prima dell'approvazione:
- Subject coerente con il nodo richiedente.
- SAN DNS e IP corrispondenti agli indirizzi dei nodi.
- Firma della CSR verificata.
- Algoritmo ECDSA P-256.

Le CSR sono state approvate manualmente tramite Kubernetes. Il default approver non approva automaticamente questo tipo di richiesta.

Verifica dei certificati:
- Certificati firmati dalla CA Kubernetes.
- Certificati validi per entrambi i nodi.
- Certificati installati nei rispettivi percorsi `kubelet-server-current.pem`.

È stata eseguita una verifica TLS dal nodo master verso entrambi i kubelet sulla porta `10250`, utilizzando la CA Kubernetes e la verifica degli indirizzi IP.

Risultato per entrambi i nodi:
- Connessione TLS stabilita.
- Protocollo TLS 1.3.
- `Verification: OK`.

Questa configurazione permette ai componenti che interrogano le API dei kubelet di verificare correttamente i certificati, senza ricorrere a opzioni che disabilitano la verifica TLS.

### 12.13 Troubleshooting AppArmor e terminazione dei container

Durante le verifiche del cluster sono stati individuati alcuni Pod che rimanevano nello stato `Terminating` per un periodo prolungato.

Le verifiche hanno evidenziato:
- Pod con `deletionTimestamp` impostato e senza finalizer.
- Sandbox dei container ancora presenti sul nodo worker.
- Containerd attivo.
- Errori del kubelet durante la terminazione dei container.

Errore ricorrente:

```text
runc did not terminate successfully:
unable to signal init: permission denied
```

L'analisi dei log del kernel sul nodo `gitops-worker` ha individuato dinieghi AppArmor relativi all'operazione `signal`, con profilo `cri-containerd.apparmor.d` e peer `runc`.

È stato quindi individuato il profilo AppArmor coinvolto:

`/etc/apparmor.d/cri-containerd.apparmor.d`

Prima della modifica è stato creato un backup:

`/etc/apparmor.d/cri-containerd.apparmor.d.backup-20261217`

È stata aggiunta la seguente regola al profilo:

```text
signal (receive) set=kill peer=runc,
```

La sintassi è stata verificata con `apparmor_parser` e il profilo è stato ricaricato.

Verifiche successive:

- `kubectl get nodes`: entrambi i nodi `Ready`.
- `kubectl get pods -A`: tutti i workload risultavano `Running` e `Ready`.
- `kubectl get pods -A | grep Terminating`: nessun risultato.
- Controllo dei log del kernel sul worker: nessun nuovo diniego AppArmor relativo ai segnali di `runc` nell'ultimo intervallo di controllo.

La situazione del cluster risulta quindi stabile al termine delle verifiche.

Non è stata dimostrata in modo definitivo la relazione causale tra la modifica del profilo e la scomparsa di tutti i problemi di terminazione. La modifica resta documentata come correzione mirata adottata durante il troubleshooting.

### 12.14 Metrics Server tramite Flux GitOps

È stato introdotto Metrics Server per raccogliere le metriche di utilizzo di CPU e memoria dei nodi Kubernetes.

L'installazione è gestita tramite Flux GitOps e Helm, utilizzando il repository ufficiale:

`https://kubernetes-sigs.github.io/metrics-server/`

Versioni utilizzate:
- Metrics Server: `v0.7.2`.
- Helm chart: `3.12.2`.

La configurazione è stata organizzata nei seguenti percorsi:

- `kubernetes/namespaces/metrics-server.yaml`: namespace dedicato.
- `kubernetes/platform/infra/metrics-server/helmrepository.yaml`: repository Helm.
- `kubernetes/platform/infra/metrics-server/helmrelease.yaml`: configurazione HelmRelease.
- `kubernetes/platform/infra/metrics-server/kustomization.yaml`: composizione delle risorse.
- `kubernetes/platform/infra/metrics-server/ca.crt`: certificato pubblico della CA Kubernetes.

La configurazione di Metrics Server utilizza:
- `--kubelet-preferred-address-types=InternalIP` per raggiungere i kubelet attraverso gli indirizzi overlay dei nodi.
- `--kubelet-certificate-authority=/etc/metrics-server/ca.crt` per verificare i certificati TLS dei kubelet.
- ConfigMap `metrics-server-ca`, montata in sola lettura nel percorso `/etc/metrics-server`.
- Intervallo di raccolta metriche configurato a 15 secondi.

Non è stata utilizzata l'opzione `--kubelet-insecure-tls`: la verifica dei certificati dei kubelet rimane attiva.

La configurazione `apiService.insecureSkipTLSVerify: true` riguarda esclusivamente la verifica TLS nella comunicazione API Server → Metrics Server (API Aggregation), ed è distinta dalla verifica TLS Metrics Server → kubelet.

Durante l'installazione è stato inizialmente rilevato lo stato `MissingEndpoints` dell'APIService, dovuto al fatto che il Pod non era ancora pronto. Dopo l'avvio e il superamento dei controlli di readiness, l'APIService è diventato disponibile.

Verifiche completate:
- Pod `metrics-server` in stato `Running` e `Ready`.
- APIService `v1beta1.metrics.k8s.io` con `Available=True`.
- Raccolta delle metriche da entrambi i nodi.
- Comando `kubectl top nodes` funzionante.

Risultato osservato il 18 dicembre 2026:

| Nodo | CPU | Memoria |
|---|---:|---:|
| `gitops-worker` | 587m (14%) | 1979Mi (25%) |
| `k8s-master` | 942m (23%) | 4230Mi (73%) |

Il consumo di memoria del nodo master viene mantenuto sotto osservazione, considerando le risorse hardware disponibili.

Le modifiche sono state pubblicate sul branch `main` nei seguenti commit:
- `83e816c feat: add Metrics Server via Flux`
- `34a8ff9 fix: set metrics server namespace correctly`

La riconciliazione GitOps è stata verificata sulla revisione `main@sha1:34a8ff9a`.

Tutte le sette Kustomization Flux risultano `Ready=True`:
- `homelab`
- `namespaces`
- `network-policies`
- `platform-infra`
- `storage-test`
- `vault-tls`
- `external-secrets`

L'installazione di Metrics Server e la verifica funzionale sono completate.

### 12.15 Attività successive
- Mantenere l'Auto Unseal di Vault in pausa; rivalutare la soluzione Transit in futuro, senza introdurre costi AWS.
- Definire una seconda copia cifrata off-site e valutare l'automazione periodica del backup con retention.
- Valutare i successivi componenti di observability, dimensionandoli sulle risorse disponibili.
- Valutare test di autoscaling tramite Horizontal Pod Autoscaler (HPA), utilizzando le metriche fornite da Metrics Server.

### 12.16 Backup a freddo di Vault e verifica del recovery

Il 19 dicembre 2026 è stata realizzata la prima procedura manuale di backup a freddo dello storage persistente di HashiCorp Vault.

L'obiettivo è conservare una copia dei dati di Vault su un computer fisico separato da quello che ospita la VM `gitops-worker`.

#### Architettura dello storage

Vault utilizza il backend `file`, con storage persistente fornito da un PVC Kubernetes:

- Namespace: `vault`.
- StatefulSet: `vault`.
- Pod: `vault-0`.
- PVC: `data-vault-0`.
- StorageClass: `local-path`.
- Reclaim policy: `Retain`.
- Nodo di storage: `gitops-worker`.
- Percorso fisico:

`/opt/local-path-provisioner/pvc-54f74ce4-17f3-438a-9373-1ac65f09d93c_vault_data-vault-0`

Il volume contiene l'intero storage interno di Vault. Il backup è stato eseguito sull'intera directory, senza selezionare singole sottodirectory.

#### Preparazione e arresto controllato

Prima della copia sono state sospese temporaneamente le risorse Flux:

- Kustomization `platform-infra`.
- HelmRelease `vault`.

Successivamente lo StatefulSet è stato portato a zero repliche:

`kubectl scale statefulset vault -n vault --replicas=0`

È stata verificata la completa terminazione del Pod `vault-0` prima di procedere alla copia.

#### Creazione dell'archivio

Sul nodo `gitops-worker` è stato creato un archivio compresso con GNU tar:

`/tmp/vault-file-backup-20261219.tar.gz`

Sono state utilizzate le opzioni:

- `--numeric-owner`: preservazione degli UID/GID numerici.
- `--xattrs`: preservazione degli attributi estesi.
- `--acls`: preservazione delle ACL.
- `-p`: preservazione dei permessi.

L'archivio risultante aveva una dimensione di circa 23 KB.

La leggibilità dell'archivio è stata verificata con `tar -tzf`, senza visualizzare il contenuto dei file di Vault.

Il file temporaneo sul worker è stato protetto con permessi `600`.

#### Trasferimento e verifica dell'integrità

L'archivio è stato trasferito tramite SCP dal worker al nodo fisico `k8s-master`.

Destinazione:

`/home/fabio/vault-backups/vault-file-backup-20261219.tar.gz`

La directory di destinazione è protetta con permessi `700`; l'archivio con permessi `600`.

È stato calcolato il checksum SHA-256 sia sul worker sia sul master.

Checksum verificato:

`58fc3aac61e96239cf79ccbcf6219bb25d2689502e2dfd0f306f6997264914b2`

I valori ottenuti sui due nodi coincidono, confermando l'integrità del trasferimento.

#### Riavvio e verifica operativa

Dopo il trasferimento sono state riprese le risorse Flux:

- `flux resume helmrelease vault -n vault`
- `flux resume kustomization platform-infra -n flux-system`

La riconciliazione della HelmRelease è stata forzata per ripristinare il numero di repliche dichiarato:

`flux reconcile helmrelease vault -n vault --force`

Lo StatefulSet è tornato a una replica e il Pod `vault-0` è stato ricreato.

Come previsto dalla configurazione Shamir, Vault è ripartito in stato `Sealed=true`. È stato effettuato l'unseal manuale utilizzando tre delle cinque chiavi originali, senza modificarne la configurazione.

Verifiche completate:

- Vault `Initialized=true`.
- Vault `Sealed=false`.
- Pod `vault-0` in stato `Running`, `Ready 1/1`.
- SecretStore `vault-backend` in stato `Valid`, `Ready=True`.
- ExternalSecret `vault-test` in stato `SecretSynced`, `Ready=True`.
- Secret Kubernetes `vault-test-secret` ancora presente.

Durante la fase in cui Vault era sealed, External Secrets Operator aveva registrato errori di autenticazione con risposta HTTP 503. Dopo l'unseal, il SecretStore è tornato valido e una nuova sincronizzazione forzata dell'ExternalSecret è terminata correttamente.

#### Risultato e limiti

Il primo backup a freddo è stato creato, trasferito e verificato tramite checksum. È stata inoltre verificata la ripartenza di Vault e la nuova lettura dei dati tramite External Secrets Operator.

È importante distinguere questa verifica da un vero test di restore: il servizio è stato riavviato utilizzando il volume originale, non ricostruendo lo storage a partire dall'archivio.

Il backup sul master costituisce una prima copia separata dal computer che ospita la VM worker, ma non rappresenta ancora una strategia off-site completa.

#### Attività future

- Definire una seconda copia cifrata off-site.
- Progettare un sistema periodico di backup con retention e verifiche automatiche.
- Valutare in futuro l'Auto Unseal, attualmente volutamente rinviato.

Il backup rimane fuori dal repository Git e non deve essere committato insieme alla configurazione Kubernetes.


### 12.17 Restore test di Vault da backup cold

Il 20 dicembre 2026 è stato completato un test di restore reale di HashiCorp Vault utilizzando l'archivio cold backup creato il 19 dicembre.

L'obiettivo era verificare che il backup fosse effettivamente utilizzabile per ricostruire Vault su uno storage indipendente, senza intervenire sull'istanza originale.

#### Preparazione dell'ambiente isolato

È stato creato un ambiente temporaneo nel namespace Kubernetes:

`vault-restore-test`

È stato predisposto un PVC indipendente:

- PVC: `vault-restore-data`.
- StorageClass: `local-path`.
- Capacità: 5 GiB.
- Nodo di storage: `gitops-worker`.

Un Pod helper Debian è stato utilizzato per trasferire ed estrarre l'archivio sul PVC isolato.

#### Trasferimento e ripristino dei dati

L'archivio originale:

`/home/fabio/vault-backups/vault-file-backup-20261219.tar.gz`

è stato copiato nel Pod helper.

Il checksum SHA-256 è stato verificato nuovamente e confrontato con quello del backup originale:

`58fc3aac61e96239cf79ccbcf6219bb25d2689502e2dfd0f306f6997264914b2`

I valori coincidevano.

L'archivio è stato estratto sul PVC indipendente utilizzando GNU tar con preservazione di ownership numerica, ACL, attributi estesi e permessi.

Sono state verificate le directory principali dello storage:

- `auth`
- `core`
- `logical`
- `sys`

Il Pod helper è stato eliminato prima dell'avvio della nuova istanza Vault, evitando l'accesso concorrente allo storage.

#### Avvio della copia ripristinata

È stato predisposto un Pod temporaneo `vault-restore`, utilizzando l'immagine `hashicorp/vault:1.21.2`.

La configurazione utilizza:

- Backend `file`.
- Percorso `/vault/data`, montato sul PVC ripristinato.
- Listener TCP limitato a `127.0.0.1:8200`.
- TLS disabilitato esclusivamente nell'ambiente isolato di test.

Non sono stati creati Service Kubernetes né collegamenti con External Secrets Operator. L'istanza originale non è stata modificata.

#### Verifiche del recovery

All'avvio, Vault ha restituito:

- `Initialized=true`
- `Sealed=true`

Questo ha confermato il riconoscimento dello stato inizializzato presente nel backup.

È stato quindi eseguito l'unseal utilizzando tre delle cinque chiavi Shamir originali, senza condividerle o modificarle.

La verifica successiva ha restituito:

- `Initialized=true`
- `Sealed=false`

Infine, è stato effettuato il login con il root token originale e una lettura di prova del percorso KV:

`secret/homelab/test`

Il comando ha restituito:

`KV read OK`

Il contenuto del secret non è stato visualizzato.

#### Risultato

Il test ha dimostrato che il backup cold del 19 dicembre è effettivamente ripristinabile.

Sono stati verificati:

- Integrità dell'archivio tramite SHA-256.
- Estrazione su storage indipendente.
- Riconoscimento dello stato inizializzato di Vault.
- Validità delle chiavi Shamir originali.
- Recupero dell'accesso tramite root token originale.
- Lettura dei dati KV ripristinati.

Il test è stato eseguito in isolamento e non ha coinvolto l'istanza Vault originale né External Secrets Operator.

#### Attività successive

- Valutare l'eventuale pulizia dell'ambiente temporaneo di restore, mantenendo il backup originale.
- Mantenere l'Auto Unseal in pausa fino a una futura decisione architetturale.
- Valutare in futuro una strategia di backup periodico e retention.

La seconda copia off-site non viene prevista al momento: il backup cold verificato rimane conservato localmente sul nodo master, fuori dal repository Git.

## 13. Gestione dei segreti con SOPS e age — 21 dicembre 2026

### 13.1 Installazione e configurazione

È stata introdotta la cifratura dei manifest Kubernetes tramite SOPS e age.

Componenti installati sul nodo `k8s-master`:

- age `1.0.0`.
- SOPS `3.13.3`.

La chiave privata age è conservata localmente sul master con permessi restrittivi e una copia di recupero è stata custodita in Bitwarden.

La chiave privata non viene inserita nel repository Git.

### 13.2 Integrazione con Flux

È stato creato il Secret Kubernetes `sops-age` nel namespace `flux-system`, contenente la chiave necessaria alla decifratura.

È stata aggiunta la configurazione `.sops.yaml`, che definisce le regole di cifratura per i manifest nel percorso:

`kubernetes/platform/ops/secrets/`

È stata introdotta la Kustomization Flux `platform-secrets`, con:

- Percorso `./kubernetes/platform/ops/secrets`.
- Dipendenza dalla Kustomization `namespaces`.
- `prune: false`.
- Decrittazione SOPS tramite il Secret `sops-age`.

### 13.3 Test funzionale

È stato creato un manifest di test cifrato con SOPS.

Sono state verificate:

- Cifratura locale del manifest.
- Decifratura locale.
- Applicazione tramite Flux.
- Creazione del Secret Kubernetes risultante.

Il test ha confermato il funzionamento della catena Git → Flux → SOPS → Kubernetes Secret.

Successivamente il manifest di test è stato rimosso dal repository. Poiché la Kustomization utilizza `prune: false`, la risorsa Kubernetes è stata eliminata manualmente.

Il Secret temporaneo è stato verificato come assente. Il Secret `sops-age` necessario alla decifratura è rimasto presente.

### 13.4 Stato

La configurazione SOPS + age è operativa e integrata in Flux.

Non sono ancora stati introdotti segreti applicativi reali attraverso questo flusso.

Restano da valutare il rafforzamento dei permessi RBAC sul Secret `sops-age` e le procedure di recupero della chiave privata.

---

## 14. Cifratura at-rest dei Secret in etcd — 21 dicembre 2026

### 14.1 Obiettivo e preparazione

È stata configurata la cifratura at-rest delle risorse Kubernetes di tipo Secret nel datastore etcd.

Prima della modifica sono stati creati:

- Uno snapshot etcd.
- Una copia del manifest originale di `kube-apiserver`.
- Una chiave AES-CBC da 32 byte.

La chiave di cifratura è stata conservata separatamente in Bitwarden. I file di backup e la configurazione contenente la chiave sono protetti con permessi restrittivi sul control plane.

### 14.2 Configurazione dell'API Server

È stata creata la configurazione:

`/etc/kubernetes/enc/encryption-config.yaml`

Il provider configurato è `aescbc`, con provider `identity` come fallback per la lettura delle risorse non cifrate.

Il manifest statico di `kube-apiserver` è stato modificato per:

- Caricare la configurazione tramite `--encryption-provider-config`.
- Montare in sola lettura la directory contenente la configurazione.
- Rendere disponibile il file al container dell'API Server.

Dopo la modifica, l'API Server è ripartito correttamente e il controllo `/readyz` ha restituito `ok`.

### 14.3 Cifratura dei Secret esistenti

È stato creato un Secret di prova e ne è stata verificata la rappresentazione direttamente in etcd.

Il prefisso riscontrato è:

`k8s:enc:aescbc:v1:key1:`

Successivamente tutti i Secret esistenti sono stati riscritti tramite Kubernetes API, in modo da applicare la cifratura anche alle risorse già presenti.

### 14.4 Verifica

Il controllo diretto dei valori archiviati in etcd ha restituito 14 occorrenze del prefisso di cifratura.

Il conteggio dei Secret tramite Kubernetes API ha restituito anch'esso 14 risorse.

La verifica ha quindi confermato che tutti i 14 Secret presenti risultavano cifrati con il provider configurato.

Sono stati inoltre verificati:

- Entrambi i nodi Kubernetes in stato `Ready`.
- Tutte le Kustomization Flux in stato `Ready`.
- Tutti gli HelmRelease in stato `Ready`.
- Il funzionamento di Vault ed External Secrets Operator, dopo il ripristino descritto nella sezione successiva.

### 14.5 Backup e considerazioni

Lo snapshot etcd e la copia del manifest originale dell'API Server sono conservati in una directory protetta sul control plane.

La chiave AES è custodita separatamente.

Lo snapshot etcd contiene dati sensibili e deve essere trattato come materiale riservato. Non deve essere inserito nel repository Git.

La cifratura at-rest protegge i dati archiviati in etcd, ma non sostituisce le procedure di backup e recovery.

---

## 15. Problema di terminazione dei Pod e profilo AppArmor — 21 dicembre 2026

### 15.1 Sintomo

Dopo alcune operazioni di riconciliazione e riavvio dei workload sono stati rilevati diversi Pod bloccati nello stato `Terminating` sul nodo `gitops-worker`.

Gli eventi Kubernetes riportavano errori `FailedKillPod`, con messaggi di runc relativi all'impossibilità di inviare segnali al processo del container per un problema di permessi.

### 15.2 Diagnosi

L'analisi dei log kernel sul worker ha evidenziato numerosi messaggi AppArmor `DENIED` associati al profilo:

`cri-containerd.apparmor.d`

L'operazione negata riguardava la ricezione del segnale `kill` da parte di `runc`.

Nel file:

`/etc/apparmor.d/cri-containerd.apparmor.d`

era già presente una regola relativa alla ricezione del segnale `kill` da parte di `runc`.

Anche il parsing del profilo mostrava la regola. Tuttavia, i log indicavano che il profilo effettivamente caricato continuava a negare l'operazione.

### 15.3 Intervento

Sul worker è stato ricaricato il profilo AppArmor:

```bash
sudo apparmor_parser -r /etc/apparmor.d/cri-containerd.apparmor.d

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
