# Publication checklist

- Original plugin and sample code. MIT is a candidate pending owner approval and a provenance review. Add the approved license and attribution before publishing.
- [PippinVR v1.2.0](https://github.com/triscuitcircuit/PippinVR/blob/v1.2.0/LICENSE) ships a GPLv3 license. Keep the runtime separately installed. Before bundling or modifying any component, review applicable source, notice and licensing obligations for that exact distribution, including Monado and MoltenVK.
- [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors/blob/master/LICENSE) uses MIT for its own code. Check the pinned release and retain applicable notices. Review each bundled library separately against the [Meta SDK terms](https://developers.meta.com/horizon/licenses/oculussdk/) and its own notices. No vendor SDK, runtime, engine or binary is included here.
- Before release, inspect the tracked tree, history and export archive for credentials, local paths, device identifiers and third-party content. Repeat the release receiver exclusion test. Do not publish debug packages.
- After headset validation, record a consented demo showing Play, moving the cube and native depth occlusion. Identify the transition between runtimes. Prepare a standalone Godot Asset Library package and submit reproducible engine or Vendors fixes upstream.
