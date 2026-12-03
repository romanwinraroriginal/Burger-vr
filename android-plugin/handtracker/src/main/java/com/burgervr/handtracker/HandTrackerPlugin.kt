package com.burgervr.handtracker

import android.graphics.Bitmap
import android.graphics.Matrix
import android.os.SystemClock
import android.util.Size
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.Executors
import kotlin.math.hypot

/**
 * Трекинг рук для Godot: камера (CameraX) + MediaPipe Hand Landmarker.
 * Отдаёт в игру JSON в том же формате, что и веб-версия: [{x,y,s,f,lm:[[x,y,z]*21]}].
 */
class HandTrackerPlugin(godot: Godot) : GodotPlugin(godot) {

    override fun getPluginName(): String = "HandTracker"

    private val executor = Executors.newSingleThreadExecutor()
    private var landmarker: HandLandmarker? = null
    private var provider: ProcessCameraProvider? = null

    @Volatile private var handsJson = "[]"
    @Volatile private var cam = "не запущена"
    @Volatile private var err = ""
    @Volatile private var handCount = 0
    @Volatile private var fps = 0
    private var frames = 0
    private var lastTick = SystemClock.uptimeMillis()

    @UsedByGodot
    fun start() {
        val act = activity ?: return
        act.runOnUiThread {
            try {
                cam = "загрузка модели"
                val base = BaseOptions.builder().setModelAssetPath("hand_landmarker.task").build()
                val opts = HandLandmarker.HandLandmarkerOptions.builder()
                    .setBaseOptions(base)
                    .setRunningMode(RunningMode.LIVE_STREAM)
                    .setNumHands(2)
                    .setMinHandDetectionConfidence(0.5f)
                    .setMinHandPresenceConfidence(0.5f)
                    .setMinTrackingConfidence(0.5f)
                    .setResultListener { result, _ -> onResult(result) }
                    .setErrorListener { e -> err = e.message ?: "ошибка трекера" }
                    .build()
                landmarker = HandLandmarker.createFromOptions(act, opts)
                cam = "запуск камеры"
                val future = ProcessCameraProvider.getInstance(act)
                future.addListener({
                    try {
                        val p = future.get()
                        provider = p
                        val analysis = ImageAnalysis.Builder()
                            .setTargetResolution(Size(640, 480))
                            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                            .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                            .build()
                        analysis.setAnalyzer(executor) { proxy -> analyze(proxy) }
                        p.unbindAll()
                        p.bindToLifecycle(act as LifecycleOwner, CameraSelector.DEFAULT_BACK_CAMERA, analysis)
                        cam = "ок"
                    } catch (e: Exception) {
                        err = e.message ?: e.toString()
                    }
                }, ContextCompat.getMainExecutor(act))
            } catch (e: Exception) {
                err = e.message ?: e.toString()
            }
        }
    }

    @UsedByGodot
    fun stop() {
        activity?.runOnUiThread {
            try {
                provider?.unbindAll()
                landmarker?.close()
                landmarker = null
                cam = "остановлена"
            } catch (e: Exception) {
                err = e.message ?: e.toString()
            }
        }
    }

    @UsedByGodot
    fun getHands(): String = handsJson

    @UsedByGodot
    fun getStatus(): String {
        val e = err.replace('"', '\'').replace('\n', ' ')
        return "{\"cam\":\"$cam\",\"hands\":$handCount,\"fps\":$fps,\"err\":\"$e\"}"
    }

    private fun analyze(proxy: ImageProxy) {
        try {
            val lm = landmarker
            if (lm != null) {
                val bmp: Bitmap = proxy.toBitmap()
                val m = Matrix()
                m.postRotate(proxy.imageInfo.rotationDegrees.toFloat())
                val rotated = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
                lm.detectAsync(BitmapImageBuilder(rotated).build(), SystemClock.uptimeMillis())
            }
        } catch (e: Exception) {
            err = e.message ?: e.toString()
        } finally {
            proxy.close()
        }
    }

    private fun d(ax: Float, ay: Float, bx: Float, by: Float): Double =
        hypot((ax - bx).toDouble(), (ay - by).toDouble())

    private fun onResult(r: HandLandmarkerResult) {
        frames++
        val now = SystemClock.uptimeMillis()
        if (now - lastTick >= 1000) {
            fps = frames
            frames = 0
            lastTick = now
        }
        val sb = StringBuilder("[")
        var n = 0
        for (hand in r.landmarks()) {
            if (hand.size < 21) continue
            if (n > 0) sb.append(',')
            val palm = d(hand[0].x(), hand[0].y(), hand[9].x(), hand[9].y()).coerceAtLeast(0.01)
            var tips = 0.0
            for (i in intArrayOf(8, 12, 16, 20)) {
                tips += d(hand[i].x(), hand[i].y(), hand[0].x(), hand[0].y())
            }
            tips /= 4.0
            val size = d(hand[5].x(), hand[5].y(), hand[17].x(), hand[17].y())
            sb.append("{\"x\":").append(hand[9].x())
            sb.append(",\"y\":").append(hand[9].y())
            sb.append(",\"s\":").append(size)
            sb.append(",\"f\":").append(if (tips / palm < 1.5) 1 else 0)
            sb.append(",\"lm\":[")
            for (i in 0 until 21) {
                if (i > 0) sb.append(',')
                sb.append('[').append(hand[i].x()).append(',').append(hand[i].y()).append(',').append(hand[i].z()).append(']')
            }
            sb.append("]}")
            n++
        }
        sb.append(']')
        handsJson = sb.toString()
        handCount = n
    }
}
