# Project Rules

- Work in small, verifiable increments. Before a significant change, explain its purpose and impact, and wait for approval before starting a new phase.
- Consider kubeadm + Calico as the existing cluster infrastructure. Do not propose K3s or Cilium as the current cluster architecture.
- Do not run destructive commands, modify system or cluster configuration, or install or uninstall software without explicit authorization.
- Do not apply Kubernetes manifests or change Flux resources without explicit authorization.
- Do not modify existing Flux resources or migrate the repository currently connected to Flux; the cluster remains connected to `gitops-lab` until explicitly authorized otherwise.
- Never commit passwords, tokens, kubeconfigs, private keys, IPs or credentials, or plaintext secrets. Secrets stored in the repository must be encrypted with SOPS; age identities must remain local.
- Do not pin chart, image, or Kubernetes API versions without verifying compatibility and the current official documentation.
- Do not add technologies or boilerplate without a clear need. Explain non-obvious architectural decisions and relevant risks.
- Keep node provisioning and configuration separate from GitOps-managed Kubernetes manifests.
- For Flux, follow the documented sequence and use `dependsOn` for dependencies. Manage CRD installation separately from the resources that use those CRDs, taking initial bootstrap into account.
- Account for the existing single control plane, limited resources, Calico IP-in-IP, and Tailscale overlay. Do not assume HA or LAN-reachable `LoadBalancer` services.
- When suggesting commands, specify whether they are for Windows PowerShell or Linux Bash, show them before execution, and explain their purpose.
- Do not create commits or push changes without approval. Use the `feat:`, `fix:`, `docs:`, `refactor:`, or `chore:` prefixes for approved commits.
- Update directly related documentation and validate behavior with the smallest targeted available check.
- Preserve the repository structure and make surgical changes. Do not delete files or directories without necessity.
