# Devices

The specifications below describe the infrastructure observed currently. Verify them again before making operational changes; they are not permanent version or compatibility requirements.

## Control Plane

- Hostname: `k8s-master`
- Host: Lenovo G50-70
- Operating system: Ubuntu Server 22.04.5 LTS
- Kubernetes: v1.30.14
- Installation: kubeadm
- CNI: Calico v3.28.0
- Role: control plane, API server and cluster orchestration
- Potential management role: Ansible management host, to confirm

## Worker

- Hostname: `gitops-worker`
- Environment: Ubuntu Server 24.04.5 LTS virtual machine in VirtualBox
- Kubernetes: v1.30.14
- Runtime: containerd
- Role: worker node for scheduling and running workloads
- Connectivity: Tailscale network between nodes

Previously estimated RAM, CPU and virtual disk values are not reported here because they have not been verified in the updated state.

## Outstanding Checks

- Confirm operating-system updates and reboot state.
- Verify actual CPU, RAM, disk and disk-health values if needed for sizing.
- Verify hostname resolution and node reachability without storing IP addresses in this repository.
- Confirm administrative access and where credentials are stored outside the repository.
- Verify suspend, laptop-lid and automatic-restart settings.
- Verify that VirtualBox and the worker host remain available when the VM is running.
