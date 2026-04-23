import 'package:emtrack/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_pages.dart';
import '../services/auth_service.dart';
import '../utils/secure_storage.dart';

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
    _anim = AnimationController(
        vsync: this, duration: const Duration(seconds: 2));
    _fade = Tween<double>(begin: 0, end: 1).animate(_anim);
    _anim.forward();
    Future.delayed(const Duration(seconds: 3), _navigate);
  }

  Future<void> _navigate() async {
    // 1. Force load storage again just to be safe
    await SecureStorage.loadAll();

    // 2. Ab values uthao
    final token = await SecureStorage.getToken();
    final user = await SecureStorage.getUserName();
    final pass = await SecureStorage.getPassword();

    print("DEBUG: Splash Token Check => $token");

    if (token != null && token.isNotEmpty) {
      // 3. Session refresh logic (Silent Login)
      if (user != null && pass != null) {
        print("🔄 Splash: Attempting silent session refresh for $user");
        // Wait mat karo, dashboard load hone do, login peeche hota rahega
        AuthService.login(user, pass);
      }
      Get.offAllNamed(AppPages.HOME);
    } else {
      print("❌ Splash: No token found, going to login");
      Get.offAllNamed(AppPages.LOGIN);
    }
  }  @override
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
