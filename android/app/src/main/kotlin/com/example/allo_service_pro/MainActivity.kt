package com.example.allo_service_pro

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Orders and messages ring and show on top of the screen. The server
        // names this channel: see supabase/functions/notify-event.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    "allo_urgent",
                    "Demandes et messages - الطلبات والرسائل",
                    NotificationManager.IMPORTANCE_HIGH,
                ),
            )
        }
    }
}
