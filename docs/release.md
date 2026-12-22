# Publication checklist

- Confirm the [MIT attribution](../LICENSE) and review provenance for the plugin, sample and artwork.
- [PippinVR v1.2.0](https://github.com/triscuitcircuit/PippinVR/blob/v1.2.0/LICENSE) ships a GPLv3 license. Keep the runtime separately installed. Before bundling or modifying any component, review applicable source, notice and licensing obligations for that exact distribution, including Monado and MoltenVK.
- [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors/blob/master/LICENSE) uses MIT for its own code. Check the pinned release and retain applicable notices. Review each bundled library separately against the [Meta SDK terms](https://developers.meta.com/horizon/licenses/oculussdk/) and its own notices. No vendor SDK, runtime, engine or binary is included here.
- Before release, inspect the tracked tree, history and export archive for credentials, local paths, device identifiers and third-party content. Repeat the release receiver exclusion test. Do not publish debug packages.
- Run `tests/package_test.sh` on macOS with Godot 4.8. Verify the SHA-256 in build/release. Test the installed ZIP in a second project with a different package ID. Check both editor languages.
- On Quest 3, check launch, USB reconnect without a restart, cube movement, behavior changes and undo. Record a consented demo without room or device identifiers. Report PippinVR and native tests separately.
- After owner approval, publish the repository, tag the tested commit and attach the versioned addon ZIP and checksum. Verify anonymous access. Review the [listing](store/listing.md) against the [Godot Asset Store guidelines](https://store.godotengine.org/guidelines/) and complete the AI disclosure at submission.
