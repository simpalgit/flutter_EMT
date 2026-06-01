import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/views/sign_up_view.dart';
import 'package:emtrack/widgets/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../utils/validators.dart';

class LoginView extends StatelessWidget {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final auth = Get.put(AuthController());

  LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // TOP logos
            Positioned(
              top: h * 0.07,
              left: 0,
              right: 0,
              child: const Column(
                children: [
                  Image(image: AssetImage("assets/images/logo.png")),
                  SizedBox(height: 15),
                  Image(
                    image: AssetImage("assets/images/logo-emtrack.png"),
                    width: 140,
                  ),
                  SizedBox(height: 5),
                  Text(
                    "Mobile",
                    style: TextStyle(
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // CENTER login card
            Center(
              child: Container(
                width: MediaQuery.of(context).size.width * 0.8,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Welcome",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // USERNAME
                      AppTextField(
                        controller: _userCtrl,
                        hintText: "Username",
                        validator: Validators.validateUsername,
                      ),
                      const SizedBox(height: 15),

                      // PASSWORD
                      Obx(() => AppTextField(
                        controller: _passCtrl,
                        hintText: "Password",
                        obscureText: !auth.showPassword.value,
                        validator: Validators.validatePassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            auth.showPassword.value
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () => auth.showPassword.toggle(),
                        ),
                      )),
                      const SizedBox(height: 15),

                      // Password reset
                      InkWell(
                        onTap: () => Get.toNamed(AppPages.PASSWORD_RESET),
                        child: const Text(
                          "Password\nReset",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textBlack),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // LOGIN BUTTON
                      Obx(() => AppPrimaryButton(
                        label: "Login",
                        isLoading: auth.isLoading.value,
                        onTap: () async {
                          if (!_formKey.currentState!.validate()) return;
                          await auth.login(
                            _userCtrl.text.trim(),
                            _passCtrl.text.trim(),
                          );
                        },
                      )),
                      const SizedBox(height: 12),

                      // SIGN UP BUTTON
                      AppOutlineButton(
                        label: "Sign Up",
                        onTap: () => Get.to(() => const SignUpWebView()),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // FOOTER
            Positioned(
              bottom: h * 0.12,
              left: 0,
              right: 0,
              child: const Column(
                children: [
                  Text(
                    "Tire inspections made easy",
                    style: TextStyle(color: AppColors.textWhite),
                  ),
                  SizedBox(height: 12),
                  AnimatedFooterTexts(),
                ],
              ),
            ),

            // COPYRIGHT
            Positioned(
              bottom: 25,
              left: 0,
              right: 0,
              child: const Center(
                child: Text(
                  "@2025 The Yokohama Rubber Co.Ltd.",
                  style: TextStyle(color: AppColors.textGrey, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedFooterTexts extends StatefulWidget {
  const AnimatedFooterTexts({super.key});

  @override
  State<AnimatedFooterTexts> createState() => _AnimatedFooterTextsState();
}

class _AnimatedFooterTextsState extends State<AnimatedFooterTexts> {
  double op1 = 0, op2 = 0, op3 = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => op1 = 1);
    });
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => op2 = 1);
    });
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => op3 = 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: op1,
          child: const _BottomText("Inspect."),
        ),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: op2,
          child: const _BottomText("Update."),
        ),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: op3,
          child: const _BottomText("Done."),
        ),
      ],
    );
  }
}

class _BottomText extends StatelessWidget {
  final String text;
  const _BottomText(this.text);

  @override
  Widget build(BuildContext context) {
    final word = text.replaceAll(".", "");
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: word,
            style: const TextStyle(
              color: AppColors.textWhite,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          const TextSpan(
            text: ".",
            style: TextStyle(
              color: Colors.yellow,
              fontWeight: FontWeight.bold,
              fontSize: 40,
            ),
          ),
        ],
      ),
    );
  }
}
