package com.chesstraptrainer.chess

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.io.OutputStreamWriter

/// Запускает Stockfish как отдельный процесс из папки нативных библиотек.
class MainActivity : FlutterActivity() {
    private val procs = HashMap<Int, Process>()
    private val writers = HashMap<Int, OutputStreamWriter>()
    private var sink: EventChannel.EventSink? = null
    private val ui = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "chesstrainer/engine_out").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(args: Any?, events: EventChannel.EventSink?) { sink = events }
            override fun onCancel(args: Any?) { sink = null }
        })
        MethodChannel(messenger, "chesstrainer/engine").setMethodCallHandler { call, result ->
            val id = call.argument<Int>("id") ?: 0
            when (call.method) {
                "start" -> {
                    try {
                        stopOne(id)
                        val f = File(applicationInfo.nativeLibraryDir, "libstockfish.so")
                        val p = ProcessBuilder(f.absolutePath).redirectErrorStream(true).start()
                        procs[id] = p
                        writers[id] = OutputStreamWriter(p.outputStream)
                        Thread {
                            try {
                                val r = BufferedReader(InputStreamReader(p.inputStream))
                                while (true) {
                                    val line = r.readLine() ?: break
                                    ui.post { sink?.success("$id|$line") }
                                }
                            } catch (_: Exception) {}
                        }.start()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("start", e.message, null)
                    }
                }
                "send" -> {
                    try {
                        val w = writers[id]
                        if (w == null) { result.success(false) } else {
                            w.write((call.argument<String>("line") ?: "") + "\n"); w.flush()
                            result.success(true)
                        }
                    } catch (e: Exception) { result.error("send", e.message, null) }
                }
                "stop" -> { stopOne(id); result.success(true) }
                else -> result.notImplemented()
            }
        }
    }

    private fun stopOne(id: Int) {
        try { writers.remove(id)?.apply { write("quit\n"); flush() } } catch (_: Exception) {}
        procs.remove(id)?.destroy()
    }

    override fun onDestroy() {
        for (id in procs.keys.toList()) stopOne(id)
        super.onDestroy()
    }
}
