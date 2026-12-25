/// نافذة Google للموقع فقط. على أندرويد يبقى الدخول بكلمة السر.
bool get googleDoorOpens => false;

Future<void> prepareGoogleDoor() async {}

/// JSON فيه idToken و refreshToken، أو error.
Future<String> openGoogleDoor(String email) async => '{"error":"unsupported"}';
