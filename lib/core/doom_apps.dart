/// An app that counts as doomscrolling.
class DoomApp {
  const DoomApp({
    required this.id,
    required this.name,
    required this.packages,
    required this.enabledByDefault,
  });

  /// Stable short id, also used as the app ID byte in the BLE payload.
  final int id;
  final String name;

  /// Android package names. TikTok ships under two.
  final List<String> packages;
  final bool enabledByDefault;
}

const List<DoomApp> kDoomApps = [
  DoomApp(
    id: 1,
    name: 'TikTok',
    packages: ['com.ss.android.ugc.trill', 'com.zhiliaoapp.musically'],
    enabledByDefault: true,
  ),
  DoomApp(
    id: 2,
    name: 'Instagram',
    packages: ['com.instagram.android'],
    enabledByDefault: true,
  ),
  DoomApp(
    id: 3,
    name: 'YouTube',
    packages: ['com.google.android.youtube'],
    enabledByDefault: true,
  ),
  DoomApp(
    id: 4,
    name: 'X',
    packages: ['com.twitter.android'],
    enabledByDefault: true,
  ),
  DoomApp(
    id: 5,
    name: 'Threads',
    packages: ['com.instagram.barcelona'],
    enabledByDefault: true,
  ),
  DoomApp(
    id: 6,
    name: 'Facebook',
    packages: ['com.facebook.katana'],
    enabledByDefault: false,
  ),
  DoomApp(
    id: 7,
    name: 'Reddit',
    packages: ['com.reddit.frontpage'],
    enabledByDefault: false,
  ),
];

/// Looks up the doom app for an Android package, or null.
DoomApp? doomAppForPackage(String? package) {
  if (package == null) return null;
  for (final app in kDoomApps) {
    if (app.packages.contains(package)) return app;
  }
  return null;
}

/// Ids of the apps that are on out of the box.
Set<int> defaultEnabledDoomAppIds() =>
    {for (final a in kDoomApps) if (a.enabledByDefault) a.id};
