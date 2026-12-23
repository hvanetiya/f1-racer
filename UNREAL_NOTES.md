# Formula Sprint in Unreal Engine — feasibility notes

This is a possible separate project for later. No Unreal project, engine
installation, Azure resources, runner or build has been created. The current
Godot game and Android workflow remain the reference.

## How to keep the laptop free of Unreal

Use a separate private repository. Source and data can be edited locally.
A remote machine would run the editor, compile C++, cook content and package
Android builds. The editor and build tools must be installed there. The
standard [GitHub Windows runner for private repositories](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
has only 14 GB of storage and 8 GB of RAM. I would keep a persistent
development machine with the engine, SDKs and shader cache on disk.

1. Before renting anything, check [Azure for Students terms](https://azure.microsoft.com/en-in/pricing/offers/ms-azr-0170p/),
   remaining balance, expiry, [regional and VM family quotas](https://learn.microsoft.com/en-us/azure/virtual-machines/windows/quotas)
   and actual GPU availability. The $100 student offer covers eligible
   educational work for up to 12 months. Verify eligibility separately for
   commercial work. No GPU capacity or number of hours is assumed.
2. For remote visual editing, look for graphics acceleration and a supported
   desktop setup. [Epic recommends](https://dev.epicgames.com/documentation/unreal-engine/hardware-and-software-specifications-for-unreal-engine?application_version=5.9)
   32 GB RAM and at least 8 GB graphics memory. Check the hourly price as
   well as storage and networking. Set a budget alert and auto-shutdown.
   Verify the VM is [deallocated](https://learn.microsoft.com/en-us/azure/virtual-machines/states-billing)
   after each session. Disks and networking can still cost money.
3. If approved later, install a fixed engine version and matching Android
   SDK, NDK, JDK and C++ tools remotely. Make one manual Android build
   first. A [self-hosted GitHub Actions runner](https://docs.github.com/en/actions/reference/runners/self-hosted-runners)
   could then invoke [Epic's Automation Tool](https://dev.epicgames.com/documentation/en-us/unreal-engine/build-operations-cooking-packaging-deploying-and-running-projects-in-unreal-engine)
   on a dedicated build machine. Restrict it to trusted private code.
   A separate GPU editor session is optional for automated compilation.

## First comparison to make later

Port one car and a short section of Spa from La Source through Raidillon.
Use the existing route points, elevation, physics constants, chase camera
behaviour and recorded test expectations as references. GDScript, scenes,
materials, input and UI need Unreal implementations. Keep original or
licensed assets and record their sources.

Compare a matching drive on the same phone at the same resolution. Measure
frame time after warm-up, stutter, temperature, battery consumption, package
size and steering latency. Start with mobile rendering, baked lighting,
reflection captures and detailed car materials. [Mobile Lumen](https://dev.epicgames.com/documentation/en-us/unreal-engine/using-lumen-global-illumination-on-mobile-in-unreal-engine)
is experimental on supported high-end Android configurations. Console-level
quality at a steady 60 FPS needs device evidence. Only consider porting the
remaining circuits, AI, rules, weather, garage and sound after this comparison.
