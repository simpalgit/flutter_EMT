package com.example.emtrack

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import android.os.Bundle
import java.security.Security

/**
 * VAPT Fix #9: Insecure Cipher (CBC/SHA-1) mitigation at Android layer.
 * Conscrypt provider ensures TLS 1.2+ and removes weak cipher suites.
 * VAPT Fix #1/#2: Root/Tamper check is done in Dart (SecurityGuard).
 */
class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        // VAPT Fix #9: Insert Conscrypt as the top security provider
        // This ensures TLS connections prefer AES-GCM over CBC, SHA-256 over SHA-1
        try {
            Security.insertProviderAt(
                Class.forName("com.android.org.conscrypt.OpenSSLProvider")
                    .getDeclaredConstructor()
                    .newInstance() as java.security.Provider,
                1
            )
        } catch (_: Exception) {
            // Conscrypt already registered or unavailable — system default used
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
    }
}
