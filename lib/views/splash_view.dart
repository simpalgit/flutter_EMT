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
    await SecureStorage.loadAll();

    final cookie = await SecureStorage.getCookie();
    final user   = await SecureStorage.getUserName();
    final pass   = await SecureStorage.getPassword();

    print("DEBUG: Cookie found: ${cookie != null}");
    print("DEBUG: Username: $user");

    if (cookie != null && cookie.isNotEmpty && user != null && pass != null) {

      AuthService.login(user, pass);

      Get.offAllNamed(AppPages.HOME);
    } else {
      Get.offAllNamed(AppPages.LOGIN);
    }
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
