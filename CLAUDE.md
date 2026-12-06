# Project Rules

- Work in small, verifiable increments. Before a significant change, explain its purpose and impact, and wait for approval before starting a new phase.
- Do not run destructive commands, modify system configuration, or install software without explicit authorization.
- Never commit passwords, tokens, kubeconfigs, private keys, or plaintext secrets. Secrets stored in the repository must be encrypted with SOPS; age identities must remain local.
- Do not pin chart, image, or Kubernetes API versions without verifying compatibility and the current official documentation.
- Do not add technologies or boilerplate without a clear need. Explain non-obvious architectural decisions and relevant risks.
- Keep node provisioning and configuration separate from GitOps-managed Kubernetes manifests.
- For Flux, follow the documented sequence and use `dependsOn` for dependencies. Manage CRD installation separately from the resources that use those CRDs, taking initial bootstrap into account.
- Account for the single control plane, limited resources, and Wi-Fi/bridged networking. Do not assume HA or LAN-reachable `LoadBalancer` services.
- When suggesting commands, specify whether they are for Windows PowerShell or Linux Bash, show them before execution, and explain their purpose.
- Do not create commits without approval. Use the `feat:`, `fix:`, `docs:`, `refactor:`, or `chore:` prefixes for approved commits.
- Update directly related documentation and validate behavior with the most targeted available check.
