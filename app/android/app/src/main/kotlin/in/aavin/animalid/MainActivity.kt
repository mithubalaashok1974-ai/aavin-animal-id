package `in`.aavin.animalid

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.opencv.android.OpenCVLoader
import org.opencv.calib3d.Calib3d
import org.opencv.core.*
import org.opencv.features2d.BFMatcher
import org.opencv.features2d.SIFT
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc
import java.util.concurrent.Executors
import kotlin.math.*

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val cache = object : LinkedHashMap<String, Features>(32, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Features>?): Boolean {
            if (size <= 64) return false
            eldest?.value?.descriptors?.release()
            return true
        }
    }
    private data class Features(val points: Array<KeyPoint>, val descriptors: Mat, val width: Int, val height: Int, val sharpness: Double)
    private data class Evidence(val inliers: Int, val matches: Int, val ratio: Double, val coverage: Double)
    private data class Candidate(val animalId: String, val path: String, val evidence: Evidence, val probability: Double)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ready = OpenCVLoader.initLocal()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aavin/muzzle").setMethodCallHandler { call, result ->
            if (call.method != "inspect" && call.method != "recognize") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (!ready) {
                result.error("ENGINE", "Recognition engine could not be loaded", null)
                return@setMethodCallHandler
            }
            worker.execute {
                try {
                    val path = call.argument<String>("path") ?: error("Image path is missing")
                    val query = extract(path, false)
                    val answer = try {
                        if (call.method == "inspect") {
                            mapOf("points" to query.points.size, "sharpness" to query.sharpness)
                        } else {
                            val references = call.argument<List<Map<String, String>>>("references") ?: emptyList()
                            val model = call.argument<Map<String, Any>>("model") ?: error("Recognition model is missing")
                            recognize(query, references, model)
                        }
                    } finally {
                        query.descriptors.release()
                    }
                    runOnUiThread { result.success(answer) }
                } catch (error: Exception) {
                    runOnUiThread { result.error("RECOGNITION", error.message ?: "Image could not be processed", null) }
                }
            }
        }
    }

    private fun extract(path: String, cacheResult: Boolean = true): Features {
        if (cacheResult) cache[path]?.let { return it }
        val gray = Imgcodecs.imread(path, Imgcodecs.IMREAD_GRAYSCALE)
        require(!gray.empty()) { "Unable to read this image" }
        val resized = Mat()
        val scale = 480.0 / max(gray.width(), gray.height())
        Imgproc.resize(gray, resized, Size((gray.width() * scale).roundToInt().toDouble(), (gray.height() * scale).roundToInt().toDouble()))
        gray.release()
        val laplacian = Mat()
        Imgproc.Laplacian(resized, laplacian, CvType.CV_64F)
        val mean = MatOfDouble()
        val deviation = MatOfDouble()
        Core.meanStdDev(laplacian, mean, deviation)
        val sharpness = deviation.toArray()[0].pow(2)
        laplacian.release(); mean.release(); deviation.release()
        val normalized = Mat()
        val clahe = Imgproc.createCLAHE(2.0, Size(8.0, 8.0))
        clahe.apply(resized, normalized)
        resized.release()
        clahe.collectGarbage()
        val keypoints = MatOfKeyPoint()
        val descriptors = Mat()
        val mask = Mat()
        val sift = SIFT.create(700, 3, 0.025, 10.0, 1.6)
        sift.detectAndCompute(normalized, mask, keypoints, descriptors)
        val features = Features(keypoints.toArray(), descriptors, normalized.width(), normalized.height(), sharpness)
        keypoints.release(); normalized.release(); mask.release(); sift.clear()
        if (cacheResult) cache[path] = features
        return features
    }

    private fun geometry(query: Features, reference: Features): Evidence {
        if (query.descriptors.rows() < 2 || reference.descriptors.rows() < 2) return Evidence(0, 0, 0.0, 0.0)
        val matcher = BFMatcher.create(Core.NORM_L2, false)
        val pairs = ArrayList<MatOfDMatch>()
        matcher.knnMatch(query.descriptors, reference.descriptors, pairs, 2)
        val good = pairs.mapNotNull { pair ->
            val values = pair.toArray()
            pair.release()
            if (values.size == 2 && values[0].distance < .77 * values[1].distance) values[0] else null
        }
        matcher.clear()
        if (good.size < 4) return Evidence(0, good.size, 0.0, 0.0)
        val src = good.map { query.points[it.queryIdx].pt }
        val dst = good.map { reference.points[it.trainIdx].pt }
        val from = MatOfPoint2f(*src.toTypedArray())
        val to = MatOfPoint2f(*dst.toTypedArray())
        val mask = Mat()
        val homography = Calib3d.findHomography(from, to, Calib3d.RANSAC, 5.0, mask, 600, .995)
        val inlierPoints = if (mask.empty()) emptyList() else src.filterIndexed { index, _ -> mask.get(index, 0)[0] != 0.0 }
        from.release(); to.release(); mask.release(); homography.release()
        val coverage = hullArea(inlierPoints) / (query.width.toDouble() * query.height)
        return Evidence(inlierPoints.size, good.size, inlierPoints.size.toDouble() / good.size, coverage)
    }

    private fun hullArea(points: List<Point>): Double {
        if (points.size < 3) return 0.0
        val sorted = points.distinctBy { Pair(it.x, it.y) }.sortedWith(compareBy<Point> { it.x }.thenBy { it.y })
        fun cross(a: Point, b: Point, c: Point) = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        fun half(ordered: List<Point>): MutableList<Point> {
            val hull = mutableListOf<Point>()
            for (point in ordered) {
                while (hull.size >= 2 && cross(hull[hull.size - 2], hull.last(), point) <= 0) hull.removeAt(hull.lastIndex)
                hull.add(point)
            }
            if (hull.isNotEmpty()) hull.removeAt(hull.lastIndex)
            return hull
        }
        val hull = half(sorted) + half(sorted.reversed())
        return abs(hull.indices.sumOf { i -> val a = hull[i]; val b = hull[(i + 1) % hull.size]; a.x * b.y - a.y * b.x }) / 2
    }

    private fun probability(evidence: Evidence, model: Map<String, Any>): Double {
        fun vector(key: String) = (model[key] as List<*>).map { (it as Number).toDouble() }
        val mean = vector("mean")
        val std = vector("std")
        val weights = vector("weights")
        val values = listOf(ln(1.0 + evidence.inliers), ln(1.0 + evidence.matches), evidence.ratio, evidence.coverage)
        val z = (model["bias"] as Number).toDouble() + values.indices.sumOf { (values[it] - mean[it]) / std[it] * weights[it] }
        return 1.0 / (1.0 + exp(-z.coerceIn(-30.0, 30.0)))
    }

    private fun recognize(query: Features, references: List<Map<String, String>>, model: Map<String, Any>): Map<String, Any?> {
        val best = mutableMapOf<String, Candidate>()
        for (entry in references) {
            val id = entry["animalId"] ?: continue
            val path = entry["path"] ?: continue
            val reference = extract(path)
            val evidence = geometry(query, reference)
            val candidate = Candidate(id, path, evidence, probability(evidence, model))
            val current = best[id]
            if (current == null || candidate.evidence.inliers > current.evidence.inliers ||
                (candidate.evidence.inliers == current.evidence.inliers && candidate.probability > current.probability)) best[id] = candidate
        }
        val ranked = best.values.sortedWith(compareByDescending<Candidate> { it.evidence.inliers }.thenByDescending { it.probability })
        val top = ranked.firstOrNull()
        val second = ranked.getOrNull(1)?.evidence?.inliers ?: 0
        val count = top?.evidence?.inliers ?: 0
        val score = top?.probability ?: 0.0
        val threshold = (model["threshold"] as Number).toDouble()
        val decision = when {
            query.points.size < 25 -> "retake"
            top == null -> "unknown"
            count >= 14 && count >= second + 6 && count >= 1.65 * second && score >= threshold -> "matched"
            count >= 8 || score >= threshold -> "uncertain"
            else -> "unknown"
        }
        return mapOf("status" to decision, "animalId" to top?.animalId, "referencePath" to top?.path,
            "inliers" to count, "runnerUp" to second, "score" to score, "points" to query.points.size, "sharpness" to query.sharpness)
    }
}
