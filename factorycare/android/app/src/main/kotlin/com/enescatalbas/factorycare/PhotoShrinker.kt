// P-18.1 – Android'de küçültme
package com.enescatalbas.factorycare

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.media.ExifInterface
import java.io.ByteArrayOutputStream
import kotlin.math.max

/**
 * Turns any photo into an upright JPEG of at most `maxBytes`, small enough for
 * a Firestore document. The result has no EXIF data, so no location either.
 */
object PhotoShrinker {
    /** Null when the file is not an image Android can decode. */
    fun shrink(path: String, maxSide: Int, maxBytes: Int): ByteArray? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val longest = max(bounds.outWidth, bounds.outHeight)
        if (longest <= 0) return null

        // Decode close to the target size: a full camera photo needs ~50 MB.
        var sample = 1
        while (longest / (sample * 2) >= maxSide) sample *= 2
        val decoded = BitmapFactory.decodeFile(
            path,
            BitmapFactory.Options().apply { inSampleSize = sample },
        ) ?: return null

        var bitmap = draw(decoded, rotation(path), maxSide)
        while (true) {
            for (quality in intArrayOf(80, 70, 60, 50)) {
                val out = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
                if (out.size() <= maxBytes) return out.toByteArray()
            }
            bitmap = draw(bitmap, 0f, max(bitmap.width, bitmap.height) * 3 / 4)
        }
    }

    private fun rotation(path: String): Float =
        when (
            ExifInterface(path).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        ) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }

    /** Scaled (never enlarged) and rotated copy on white, as JPEG has no alpha. */
    private fun draw(source: Bitmap, degrees: Float, maxSide: Int): Bitmap {
        val scale = minOf(1f, maxSide.toFloat() / max(source.width, source.height))
        val w = max(1, Math.round(source.width * scale))
        val h = max(1, Math.round(source.height * scale))
        val sideways = degrees == 90f || degrees == 270f
        val target = Bitmap.createBitmap(
            if (sideways) h else w,
            if (sideways) w else h,
            Bitmap.Config.ARGB_8888,
        )
        val matrix = Matrix().apply {
            postScale(w.toFloat() / source.width, h.toFloat() / source.height)
            postTranslate(-w / 2f, -h / 2f)
            postRotate(degrees)
            postTranslate(target.width / 2f, target.height / 2f)
        }
        Canvas(target).apply {
            drawColor(Color.WHITE)
            drawBitmap(source, matrix, android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG))
        }
        source.recycle()
        return target
    }
}
