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
  bool hasError = false;
  InAppWebViewController? _webViewController;

  static const String _signUpUrl = 'https://www.yokohamaotr.com/emtrack';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sign Up"),
        leading: IconButton(
          icon: Icon(Icons.adaptive.arrow_back),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                isLoading = true;
                hasError = false;
              });
              _webViewController?.reload();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri(_signUpUrl),
              headers: {
                'User-Agent':
                    'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148',
              },
            ),
            initialSettings: InAppWebViewSettings(
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              javaScriptEnabled: true,
              javaScriptCanOpenWindowsAutomatically: true,
              mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
              domStorageEnabled: true,
              databaseEnabled: true,
              resourceCustomSchemes: [],
              isInspectable: false,
              disableDefaultErrorPage: false,
            ),
            onWebViewCreated: (controller) {
              _webViewController = controller;
            },
            onLoadStart: (controller, url) {
              if (mounted) {
                setState(() {
                  isLoading = true;
                  hasError = false;
                });
              }
            },
            onLoadStop: (controller, url) async {
              if (mounted) {
                setState(() => isLoading = false);
              }
            },
            onReceivedError: (controller, request, error) {
              print('❌ WebView error: ${error.description}');
              if (mounted) {
                setState(() {
                  isLoading = false;
                  hasError = true;
                });
              }
            },
            onReceivedHttpError: (controller, request, errorResponse) {
              print('❌ WebView HTTP error: ${errorResponse.statusCode}');
              if (mounted) {
                setState(() {
                  isLoading = false;
                  hasError = true;
                });
              }
            },
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              return NavigationActionPolicy.ALLOW;
            },
          ),

          if (isLoading)
            const Center(child: CircularProgressIndicator(color: Colors.red)),

          if (!isLoading && hasError)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 60, color: Colors.grey),
                  const SizedBox(height: 12),
                  const Text(
                    'Page load nahi hui',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Dobara Try Karo'),
                    onPressed: () {
                      setState(() {
                        isLoading = true;
                        hasError = false;
                      });
                      _webViewController?.loadUrl(
                        urlRequest: URLRequest(url: WebUri(_signUpUrl)),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
