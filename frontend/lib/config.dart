import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

// The server's address - the one place to change it (e.g. for a remote server).
// The Android emulator reaches the computer it runs on at 10.0.2.2
// (127.0.0.1 there would be the emulator itself); the web and desktop versions
// run on the computer, so localhost works.
final String serverUrl = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? 'http://10.0.2.2:8000'
    : 'http://localhost:8000';
