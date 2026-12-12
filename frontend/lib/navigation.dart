import 'package:flutter/widgets.dart';

// Tells a screen when the screen above it closes, so My Reports can reload
// when the resident comes back from Confirmation (Done or Back) or Details.
// Registered once in MaterialApp.navigatorObservers.
final RouteObserver<ModalRoute<void>> routeObserver = RouteObserver<ModalRoute<void>>();
