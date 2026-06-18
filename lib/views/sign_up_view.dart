import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';

class SignUpWebView extends StatefulWidget {
  const SignUpWebView({super.key});

  @override
  State<SignUpWebView> createState() => _SignUpWebViewState();
}

class _SignUpWebViewState extends State<SignUpWebView> {
  bool isLoading = true;

  void _stopLoading() {
    if (mounted && isLoading) setState(() => isLoading = false);
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 10), _stopLoading);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sign Up"),
        leading: IconButton(
          icon: Icon(Icons.adaptive.arrow_back),
          onPressed: () => Get.back(),
        ),
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri('https://www.yokohamaotr.com/emtrack'),
            ),
            initialSettings: InAppWebViewSettings(
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
            ),
            onLoadStop: (controller, url) {
              _stopLoading();
            },
            onReceivedError: (controller, request, error) {
              _stopLoading();
            },
            onReceivedHttpError: (controller, request, response) {
              _stopLoading();
            },
          ),
          if (isLoading)
            const Center(
              child: CircularProgressIndicator(color: Colors.red),
            ),
        ],
      ),
    );
  }
}