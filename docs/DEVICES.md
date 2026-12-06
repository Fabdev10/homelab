# Devices

The specifications below were provided as the project's starting point. Verify exact models, system state, addresses, and administrative access before provisioning.

## Control Plane

- Lenovo G50-70
- Ubuntu 22.04.5 LTS
- Intel i5-4210U
- 5.7 GB RAM
- 465 GB HDD
- Wi-Fi connection
- Planned role: K3s control plane and Ansible management host

## Worker

- Lenovo host running Windows 11 and VirtualBox
- Ubuntu Server 24.04.4 LTS VM
- 8 GB RAM, 4 CPUs, 60 GB virtual disk
- Bridged network adapter over the host's Intel AX211 Wi-Fi
- Linux username: `gitops`
- Planned role: K3s worker

## Outstanding Checks

- Confirm operating-system versions and update status, hostnames, and administrative access.
- Check available disk space, disk health, and resources actually available to the VM.
- Confirm that the VM has a stable LAN address and is reachable from the control plane.
- Document where credentials are stored outside the repository; do not put them here.
- Check suspend, laptop-lid, and automatic-restart-after-power-loss settings.
