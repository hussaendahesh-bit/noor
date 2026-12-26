import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

final plugin = FlutterLocalNotificationsPlugin();

const details = NotificationDetails(
  android: AndroidNotificationDetails('adhan_v1', 'الأذان',
      importance: Importance.max,
      priority: Priority.max,
      sound: RawResourceAndroidNotificationSound('adhan'),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm),
);

Future<void> add(int id, String title, int ms) => plugin.zonedSchedule(
    id, title, 'حان الآن وقت الصلاة',
    tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, ms), details,
    androidScheduleMode: AndroidScheduleMode.alarmClock);

Future<void> queue = Future.value();

void onMessage(JavaScriptMessage m) {
  queue = queue.then((_) async {
    final data = jsonDecode(m.message) as Map<String, dynamic>;
    if (data['test'] == true) {
      await add(999, 'تجربة الأذان',
          DateTime.now().millisecondsSinceEpoch + 20000);
    } else if (data['stop'] == true) {
      await plugin.cancel(999);
    } else {
      await plugin.cancelAll();
      var id = 0;
      for (final p in data['list'] as List) {
        final ms = (p['t'] as num).toInt();
        if (ms > DateTime.now().millisecondsSinceEpoch) {
          await add(id++, 'أذان ${p['n']}', ms);
        }
      }
    }
  }).catchError((e) => debugPrint('$e'));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  await plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher')));

  final web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..addJavaScriptChannel('NoorBridge', onMessageReceived: onMessage);
  (web.platform as AndroidWebViewController)
      .setGeolocationPermissionsPromptCallbacks(onShowPrompt: (r) async {
    final ok = (await Permission.locationWhenInUse.request()).isGranted;
    return GeolocationPermissionsResponse(allow: ok, retain: ok);
  });

  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SafeArea(child: WebViewWidget(controller: web)))));

  final android = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await android?.requestNotificationsPermission();
  await android?.requestExactAlarmsPermission();
  await web.loadFlutterAsset('assets/index.html');
}
