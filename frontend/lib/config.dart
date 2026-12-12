import 'package:flutter/foundation.dart' show kIsWeb;

// The server's address - the one place to change it (e.g. for a remote server).
// The Android emulator reaches the computer it runs on at 10.0.2.2
// (127.0.0.1 there would be the emulator itself); the web version runs on the
// computer, so localhost works.
const String serverUrl = kIsWeb ? 'http://localhost:8000' : 'http://10.0.2.2:8000';
