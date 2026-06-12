// ─────────────────────────────────────────────────────────────
//  splash_view.dart — OLD APP JAISA SIMPLE FLOW
//
//  App open → Logo dikhao → Token check → HOME ya LOGIN
//  Koi Security check nahi, koi encryption nahi, koi hang nahi
// ─────────────────────────────────────────────────────────────

import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/network_sync_servives.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/app_lifecycle.dart';
import 'package:emtrack/utils/app_logger.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_pages.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();

    // Logo fade in — turant, koi delay nahi
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(_anim);
    _anim.forward();

    _start();
  }

  Future<void> _start() async {
    // Hive + Storage init aur 2s timer — dono parallel
    await Future.wait([
      Future.delayed(const Duration(seconds: 2)),
      _initServices(),
    ]);

    if (mounted) _navigate();
  }

  Future<void> _initServices() async {
    try {
      await SyncHiveService.init();
      await OfflineHiveService.init();
      await SecureStorage.loadAll();

      ManualSyncService.setup(
        baseUrl: ApiConstants.baseUrl,
        getCookie: SecureStorage.getCookie,
        enableAutoSync: true,
      );

      Get.put(GlobalLogoutHandler(), permanent: true);
      Get.put(AppLifecycleService(), permanent: true);

      AppLogger.d('✅ Services ready');
    } catch (e) {
      AppLogger.d('⚠️ Init error (continuing): $e');
    }
  }

  void _navigate() async {
    // Old app jaisa: sirf token check — hai to andar, nahi to login
    final username = await SecureStorage.getUserName();
    final token    = await SecureStorage.getToken();

    final loggedIn = username != null && username.isNotEmpty
        && token    != null && token.isNotEmpty;

    AppLogger.d('🚀 user=$username | token=${token != null ? "OK" : "NULL"} | loggedIn=$loggedIn');

    if (!loggedIn) {
      Get.offAllNamed(AppPages.LOGIN);
      return;
    }

    // Hive mein data hai to HOME, warna DOWNLOAD
    bool hasData = false;
    try {
      hasData = OfflineHiveService.getVehicles().isNotEmpty
          || OfflineHiveService.getMasterData() != null;
    } catch (_) {}

    AppLogger.d('→ ${hasData ? "HOME" : "DOWNLOAD"}');
    Get.offAllNamed(hasData ? AppPages.HOME : AppPages.DOWNLOAD);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo.png', width: 180),
              const SizedBox(height: 15),
              Image.asset('assets/images/apk_logo.png', width: 150),
            ],
          ),
        ),
      ),
    );
  }
}
