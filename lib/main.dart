import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart' hide callbackDispatcher;
import 'package:invoicely/core/constants/deviceId.dart';
import 'package:invoicely/core/services/background_worker.dart';
import 'package:invoicely/core/services/notification_service.dart';
import 'package:invoicely/core/theme/app_theme.dart';
import 'package:invoicely/core/utils/fade_through_route.dart';
import 'package:invoicely/data/database/providers.dart';
import 'package:invoicely/features/invoice/view/invoice_form_screen.dart';
import 'package:invoicely/features/products/providers/product_providers.dart';
import 'package:invoicely/features/settings/providers/settings_providers.dart';
import 'package:invoicely/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:invoicely/features/sync/data/network/local_sync_server.dart';
import 'package:invoicely/features/sync/provider/sync_provider.dart';
import 'package:invoicely/routing/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

const String _firstRunDoneKey = 'immediate_invoice_check_done';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sharedPrefs = await SharedPreferences.getInstance();
  final deviceId = await Deviceid(sharedPrefs).getOrCreate();

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sharedPrefs),
      deviceIdProvider.overrideWith((ref) => deviceId),
    ],
  );

  final db = container.read(appDatabaseProvider);

  // for testing server feat
  // if (kDebugMode) {
  //   final datasource = SyncLocalDatasource(db);
  //   final server = LocalSyncServer(
  //     localDatasource: datasource,
  //     deviceId: 'debug-device-01',
  //   );

  //   await server.start(address: InternetAddress.anyIPv4, port: 8080);
  //   debugPrint('Sync Server listening on port: ${server.port}');
  // }

  if (Platform.isAndroid) {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    await NotificationService.instance.init(db);
    await NotificationService.instance.scheduleDaily9AMReminder();
    await Workmanager().initialize(callbackDispatcher);

    final now = DateTime.now();
    var firstTarget = DateTime(now.year, now.month, now.day, 9, 0, 0);

    if (now.isAfter(firstTarget)) {
      firstTarget = firstTarget.add(const Duration(days: 1));
    }
    await Workmanager().registerOneOffTask(
      dailyInvoiceTask,
      dailyInvoiceTask,
      initialDelay: firstTarget.difference(now),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: false,
      ),
    );
    final alreadyRan = sharedPrefs.getBool(_firstRunDoneKey) ?? false;
    if (!alreadyRan) {
      await Workmanager().registerOneOffTask(
        immediateFirstRuncInvoiceTask,
        immediateFirstRuncInvoiceTask,
        initialDelay: Duration.zero,
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(
          networkType: NetworkType.notRequired,
          requiresBatteryNotLow: false,
        ),
      );
    }
  }

  runApp(UncontrolledProviderScope(container: container, child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  @override
  void initState() {
    super.initState();
    // Drain any cold-start notification payload once the widget tree is live
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.drainPendingPayload();
    });
    if (Platform.isAndroid) {
      _checkInitialLaunch();
      _listenForWidgetClicks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeControllerProvider);
    final primaryColor = ref.watch(colorControllerProvider);
    return MaterialApp(
      title: 'Invoicely',
      theme: AppTheme.lightTheme(primaryColor),
      darkTheme: AppTheme.darkTheme(primaryColor),
      themeMode: themeMode,
      home: const MainShell(),
      debugShowCheckedModeBanner: false,
      navigatorKey: NotificationService.instance.navigatorKey,
    );
  }
}

Future<void> _checkInitialLaunch() async {
  final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
  _handleWidgetUri(uri);
}

void _listenForWidgetClicks() {
  HomeWidget.widgetClicked.listen(_handleWidgetUri);
}

void _handleWidgetUri(Uri? uri) {
  if (uri == null) {
    return;
  }
  if (uri.host == 'invoice' && uri.pathSegments.contains("new")) {
    NotificationService.instance.navigatorKey.currentState?.push(
      FadeThroughRoute(page: InvoiceFormScreen()),
    );
  }
}
