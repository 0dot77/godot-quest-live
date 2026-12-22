# Security and privacy

Use Quest Live only with trusted project files, a trusted workstation and a development headset. The debug receiver can run GDScript with the app's privileges. The code is not sandboxed. The connection uses a fresh challenge and HMAC for each request and response. Loopback TCP through ADB reverse does not provide confidentiality.

- Wireless ADB uses unencrypted TCP port 5555. Use a trusted private network only. Reattach USB and explicitly select USB only to close the listener. Closing the editor does not disable wireless debugging.
- Only enable USB debugging for computers you trust. Check the selected serial before installing or restarting an app.
- Keep the Android debug APK and Godot project metadata private. Both contain a shared key. Anyone who obtains it and controls the local connection could send code to the receiver. Never publish a debug build as a demo.
- To rotate the key, close the project, remove only the secret entry in the quest_live section of `.godot/editor/project_metadata.cfg`, reopen the project, re-export, and replace every affected debug install. Remove obsolete builds and revoke untrusted USB authorizations.
- The sample requests spatial permission for scene and anchor features. It stores pin identifiers locally. The sample sends no camera images. A paired editor can request root-relative room geometry from the debug app. The Spatial dock requests it only on import. Enabling Show Quest pose also sends live XR camera transforms and scan alignment over the authenticated connection. Hands and controllers is a separate opt-in for live joint positions, controller poses and scan alignment. Neither stream is stored in the scene or room file. Treat the workstation and its key as authorized to access the room. Keep unencrypted .qlroom files outside shared folders and export filters. A behavior you write can access data available to the app.
- Release builds must omit the receiver and key. Check custom export filters and inspect the resulting archive. Disable the plugin when it is not needed to stop its localhost listener.

Report vulnerabilities privately through GitHub's private vulnerability reporting feature when available. Do not put secrets, unredacted device logs, room captures, APKs or exploit details in public issues.

Scene reload sends source code for referenced runtime scripts, plus their static dependencies. The debug client stages a partial transfer and extracted resources in app-private storage and removes them after loading. Forced termination may leave temporary files on the device. Avoid embedding secrets in scripts or assets.
