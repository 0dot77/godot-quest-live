# Contributing

Until licensing and publication are settled, keep work local. Use the [README checks](README.md#run-the-checks) before proposing changes. Include a focused regression test, reproduction steps, expected and observed behavior, and the relevant [compatibility row](docs/compatibility.md). Label fixture results and physical observations separately.

Keep the debug receiver out of release exports. Never attach a debug APK, signing material, editor metadata, device serials, room imagery, raw depth captures, private paths or unredacted logs. Describe any new dependency, its exact version, license and redistribution requirements. Use synthetic fixtures for device failures.
