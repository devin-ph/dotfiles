# Hardware stability workarounds stay outside this repo and are never changed by it

The machine this repo is built on has two faulty CPU cores (3 and 5). It stays stable only because of kernel arguments on the rEFInd entry (`nr_cpus=6 processor.max_cstate=1 panic=10 oops=panic softlockup_panic=1 nmi_watchdog=panic zswap.enabled=0 efi_pstore.pstore_disable=0`) and three services: `offline-core3.service`, `corruption-watch.service` and `rasdaemon`. They belong to this hardware, not to the desktop, so they are not configs, are not part of the `system` config (ADR-0001), and no cleanup or polish work edits, moves or "fixes" them.

## Consequences

- Arguments may be appended to the kernel command line (quiet boot, for example), but every existing argument is kept as it is. The command line lives only in the boot theme repo's `entries.conf`.
- A crash, panic or reboot loop is not a reason to change them. Diagnose it from the pstore and rasdaemon records first.
- `processor.max_cstate=1` leaves suspend-to-idle no idle state to use, so the clock keeps running through a suspend and the SoC never reaches its deepest sleep. ADR-0007 deals with what that breaks; the argument stays.
