package com.team404found.teamaplus

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createDeadlineChannel()
    }

    // 마감 알림 채널 (중요도 높음 → 앱 밖에 있을 때 화면 위 팝업으로 뜬다)
    // AndroidManifest.xml에서 푸시 기본 채널로 지정해 두어서, 서버(FCM) 알림이 이 채널로 들어온다.
    // 이미 있으면 다시 만들지 않는다 (안드로이드가 알아서 무시).
    private fun createDeadlineChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            DEADLINE_CHANNEL_ID,
            "마감 알림",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "업무 마감 3일 전 · 하루 전 · 당일 · 지연 알림"
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    companion object {
        const val DEADLINE_CHANNEL_ID = "deadline_alerts"
    }
}
