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
import java.util.concurrent.Executors

/// Запускает Stockfish как отдельный процесс из папки нативных библиотек.
class MainActivity : FlutterActivity() {
    private val procs = HashMap<Int, Process>()
    private val writers = HashMap<Int, OutputStreamWriter>()
    private var sink: EventChannel.EventSink? = null
    private val ui = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    /// Сеть NNUE лежит в ассетах, а движку нужен обычный файл: копируем один раз.
    private fun netFile(name: String, size: Long): String {
        val f = File(filesDir, name)
        if (f.length() != size) {
            // Сети прошлых версий больше не нужны.
            filesDir.listFiles()?.filter { it.name.endsWith(".nnue") && it.name != name }?.forEach { it.delete() }
            val tmp = File(filesDir, "$name.tmp")
            assets.open("flutter_assets/assets/$name").use { i ->
                tmp.outputStream().use { o -> i.copyTo(o) }
            }
            if (!tmp.renameTo(f)) throw IllegalStateException("rename")
        }
        return f.absolutePath
    }

    /// На arm64 с инструкциями dotprod берём более быструю сборку.
    private fun engineFile(): File {
        val dir = applicationInfo.nativeLibraryDir
        val fast = File(dir, "libstockfish_dp.so")
        val dotprod = try { File("/proc/cpuinfo").readText().contains("asimddp") } catch (_: Exception) { false }
        return if (fast.exists() && dotprod) fast else File(dir, "libstockfish.so")
    }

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
                "net" -> {
                    val name = call.argument<String>("name")!!
                    val size = (call.argument<Number>("size")!!).toLong()
                    io.execute {
                        try {
                            val path = netFile(name, size)
                            ui.post { result.success(path) }
                        } catch (e: Exception) {
                            ui.post { result.error("net", e.message, null) }
                        }
                    }
                }
                "start" -> {
                    try {
                        stopOne(id)
                        val f = engineFile()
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
