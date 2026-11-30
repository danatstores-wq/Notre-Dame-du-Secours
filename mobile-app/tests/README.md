# Parish media action tests

Run from this directory with `npm test`.

The test suite executes the actual delegated click listener extracted from the root parish page in a small mocked WebView environment. It verifies that the video download and share buttons send the exact native bridge message and URL, and that the button is restored after dispatch.

It also checks the Android WebView message guard, native video action routing, URL/HTTP/file validation, and the native sharing and gallery APIs.

These automated tests verify JavaScript wiring and handler configuration. They do not replace the final physical Android device check for Android permissions, MediaStore gallery insertion, and the system share chooser.
