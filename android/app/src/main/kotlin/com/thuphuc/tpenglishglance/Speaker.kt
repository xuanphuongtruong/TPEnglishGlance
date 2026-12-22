package com.thuphuc.tpenglishglance

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import java.util.Locale

/** Đọc bằng giọng Mỹ của máy. [done] luôn được gọi đúng một lần, trên main thread. */
object Speaker {
    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ready = false
    private val waiting = mutableListOf<(Boolean) -> Unit>()
    private val callbacks = mutableMapOf<String, (Boolean) -> Unit>()
    private var counter = 0

    private fun withTts(c: Context, cb: (Boolean) -> Unit) {
        if (ready) return cb(true)
        waiting += cb
        if (tts != null) return
        tts = TextToSpeech(c.applicationContext) { status ->
            // setLanguage gọi sang tiến trình khác, có máy mất vài giây: không chạy trên main thread.
            main.post {
                val t = tts
                Thread {
                    val ok = status == TextToSpeech.SUCCESS && t != null &&
                        t.setLanguage(Locale.US) >= TextToSpeech.LANG_AVAILABLE
                    main.post { onInit(ok) }
                }.start()
            }
        }
    }

    /** Khởi động bộ đọc trước để lần bấm đầu không phải chờ. */
    fun warmUp(c: Context) = withTts(c) {}

    private fun onInit(ok: Boolean) {
        val t = tts
        ready = ok
        if (ready) t!!.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String) {}
            override fun onDone(id: String) = finish(id, true)
            override fun onStop(id: String, interrupted: Boolean) = finish(id, true)
            @Deprecated("Deprecated in Java")
            override fun onError(id: String) = finish(id, false)
            override fun onError(id: String, code: Int) = finish(id, false)
        }) else {
            t?.shutdown()
            tts = null // lần bấm sau thử lại, phòng khi người dùng vừa cài giọng
        }
        waiting.toList().also { waiting.clear() }.forEach { it(ready) }
    }

    private fun finish(id: String, ok: Boolean) {
        main.post { callbacks.remove(id)?.invoke(ok) }
    }

    fun speak(c: Context, text: String, rate: Float, done: (Boolean) -> Unit) {
        withTts(c) { ok ->
            if (!ok) return@withTts done(false)
            val am = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
            val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attrs).build()
            am.requestAudioFocus(focus)
            val id = "w${counter++}"
            callbacks[id] = { r ->
                Log.i("GlanceSpeaker", "spoke '$text' ok=$r")
                am.abandonAudioFocusRequest(focus)
                done(r)
            }
            tts!!.setAudioAttributes(attrs)
            tts!!.setSpeechRate(rate)
            if (tts!!.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) finish(id, false)
        }
    }
}
