package com.civicpulse.civicpulse_flutter

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "civicpulse/maps")
      .setMethodCallHandler { call, result ->
        if (call.method == "openDirections") {
          val lat = call.argument<Double>("lat")
          val lng = call.argument<Double>("lng")
          if (lat == null || lng == null) {
            result.error("INVALID_ARGS", "Missing coordinates", null)
            return@setMethodCallHandler
          }
          val geoUri = Uri.parse("geo:$lat,$lng?q=$lat,$lng(CivicPulse%20Pothole)")
          val geoIntent = Intent(Intent.ACTION_VIEW, geoUri).apply {
            setPackage("com.google.android.apps.maps")
          }
          try {
            if (geoIntent.resolveActivity(packageManager) != null) {
              startActivity(geoIntent)
            } else {
              val webUri = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng")
              startActivity(Intent(Intent.ACTION_VIEW, webUri))
            }
            result.success(true)
          } catch (e: Exception) {
            val webUri = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng")
            startActivity(Intent(Intent.ACTION_VIEW, webUri))
            result.success(true)
          }
        } else {
          result.notImplemented()
        }
      }
  }
}
