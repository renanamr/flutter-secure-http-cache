package br.ufrn.flutter_secure_http_cache

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.security.KeyStore
import javax.crypto.KeyGenerator

class FlutterSecureHttpCachePlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        context = flutterPluginBinding.applicationContext
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "flutter_secure_http_cache")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        val alias = call.argument<String>("alias") ?: "default_alias"
        try {
            when (call.method) {
                "getPlatformVersion" -> {
                    result.success("Android ${android.os.Build.VERSION.RELEASE}")
                }
                "generateKey" -> {
                    generateAesKey(alias)
                    result.success(true)
                }
                "getKey" -> {
                    val exists = keyExists(alias)
                    if (exists) {
                        result.success(mapOf("alias" to alias))
                    } else {
                        result.success(null)
                    }
                }
                "rotateKey" -> {
                    generateAesKey(alias)
                    result.success(true)
                }
                "deleteKey" -> {
                    deleteKeyEntry(alias)
                    result.success(true)
                }
                "saveCredential" -> {
                    val value = call.argument<String>("value") ?: ""
                    saveEncryptedPreference(alias, value)
                    result.success(true)
                }
                "getCredential" -> {
                    val value = getEncryptedPreference(alias)
                    result.success(value)
                }
                "deleteCredential" -> {
                    deleteEncryptedPreference(alias)
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        } catch (e: Exception) {
            result.error("KEYSTORE_ERROR", e.message, null)
        }
    }

    private fun generateAesKey(alias: String) {
        val keyGenerator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore"
        )
        val keyGenParameterSpec = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGenerator.init(keyGenParameterSpec)
        keyGenerator.generateKey()
    }

    private fun keyExists(alias: String): Boolean {
        val keyStore = KeyStore.getInstance("AndroidKeyStore")
        keyStore.load(null)
        return keyStore.containsAlias(alias)
    }

    private fun deleteKeyEntry(alias: String) {
        val keyStore = KeyStore.getInstance("AndroidKeyStore")
        keyStore.load(null)
        if (keyStore.containsAlias(alias)) {
            keyStore.deleteEntry(alias)
        }
    }

    private fun saveEncryptedPreference(alias: String, value: String) {
        val prefs = context.getSharedPreferences("secure_cache_prefs", Context.MODE_PRIVATE)
        prefs.edit().putString(alias, value).apply()
    }

    private fun getEncryptedPreference(alias: String): String? {
        val prefs = context.getSharedPreferences("secure_cache_prefs", Context.MODE_PRIVATE)
        return prefs.getString(alias, null)
    }

    private fun deleteEncryptedPreference(alias: String) {
        val prefs = context.getSharedPreferences("secure_cache_prefs", Context.MODE_PRIVATE)
        prefs.edit().remove(alias).apply()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }
}
