package dev.nulltogeek.codexremote.web

import android.app.Activity
import android.app.AlertDialog
import android.content.DialogInterface
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.widget.ImageView
import kotlinx.coroutines.*
import java.io.File
import kotlin.math.roundToInt

internal fun previewPdf(activity: Activity, scope: CoroutineScope, file: File, closed: () -> Unit): AlertDialog {
    val image = ImageView(activity).apply {
        adjustViewBounds = true
        scaleType = ImageView.ScaleType.FIT_CENTER
        contentDescription = file.name
    }
    val dialog = AlertDialog.Builder(activity).setTitle(file.name).setView(image)
        .setNeutralButton("Previous", null).setNegativeButton("Next", null)
        .setPositiveButton("Close", null).create()
    var page = 0
    var rendering: Job? = null
    fun render() {
        val previous = dialog.getButton(DialogInterface.BUTTON_NEUTRAL)
        val next = dialog.getButton(DialogInterface.BUTTON_NEGATIVE)
        previous.isEnabled = false
        next.isEnabled = false
        rendering = scope.launch {
            try {
                val (bitmap, count) = withContext(Dispatchers.IO) {
                    val fd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                    val renderer = try { PdfRenderer(fd) } catch (e: Exception) { fd.close(); throw e }
                    renderer.use {
                        val count = it.pageCount
                        it.openPage(page).use { pdfPage ->
                            val scale = 1600.0 / maxOf(1, pdfPage.width, pdfPage.height)
                            val bitmap = Bitmap.createBitmap(maxOf(1, (pdfPage.width * scale).roundToInt()),
                                maxOf(1, (pdfPage.height * scale).roundToInt()), Bitmap.Config.ARGB_8888)
                            bitmap.eraseColor(Color.WHITE)
                            pdfPage.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            bitmap to count
                        }
                    }
                }
                image.setImageBitmap(bitmap)
                dialog.setTitle("${file.name} · ${page + 1}/$count")
                previous.isEnabled = page > 0
                next.isEnabled = page + 1 < count
            } catch (e: CancellationException) { throw e }
            catch (_: Exception) {
                dialog.setTitle("Could not preview this PDF")
                dialog.setMessage("The PDF may be damaged or password-protected.")
            }
        }
    }
    dialog.setOnDismissListener { rendering?.cancel(); image.setImageDrawable(null); closed() }
    dialog.show()
    dialog.getButton(DialogInterface.BUTTON_NEUTRAL).setOnClickListener { page--; render() }
    dialog.getButton(DialogInterface.BUTTON_NEGATIVE).setOnClickListener { page++; render() }
    render()
    return dialog
}
