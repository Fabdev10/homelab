# Power and Continuity

Power availability and behavior after power is restored have not yet been verified. No UPS or other equipment is assumed.

The cluster currently has one physical control-plane node and one VM worker. The worker host and VirtualBox environment must remain available for the worker to operate.

## Information to Gather

- Approximate power consumption of the Lenovo G50-70 and Windows host while the VM is running.
- Laptop behavior on continuous power and battery, including recovery after an outage.
- BIOS/UEFI settings for powering on after power is restored.
- Ubuntu and Windows suspend settings, including laptop-lid behavior.
- Battery health and runtime, if a battery is present and usable.
- Impact of unexpected shutdowns on the HDD, VM, and cluster state.

## Operational Considerations

The control plane and worker depend on two physical machines, and the worker also depends on the Windows host and VirtualBox. If the host shuts down, the VM and worker become unavailable. The single control plane remains a single point of failure.

Before defining automatic startup or shutdown procedures, verify the systems' actual settings and choose a safe procedure for workloads. No UPS, automation, or power-setting changes are configured in this phase.
