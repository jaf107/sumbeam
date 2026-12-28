/// Keeps everything on this device instead of our server. Off until Mahin turns it on with `--dart-define=ON_DEVICE=true`.
const onDevice = bool.fromEnvironment('ON_DEVICE');
