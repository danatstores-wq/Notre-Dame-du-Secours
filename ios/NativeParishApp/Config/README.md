# Firebase iOS configuration

Register an iOS app in the existing Firebase project `notre-dame-du-secours` using this exact bundle identifier:

`com.notredamedusecours.parish`

Download the iOS app's `GoogleService-Info.plist` from Firebase Console and place it in this `Config/` directory. The XcodeGen project copies this directory into the app bundle, and the native app looks for the plist inside the bundled `Config` directory.

Do not commit the real plist to the public repository. The folder is included as a resource, but the actual configuration file is ignored by Git. Add it only to a protected local build environment or a secured CI secret/file workflow.

This file is intentionally not a substitute for the real Firebase configuration. Until the plist is provided, the app will display that Firebase is not configured and authentication will remain unavailable.
