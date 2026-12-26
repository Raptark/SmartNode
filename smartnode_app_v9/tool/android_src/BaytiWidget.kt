package __PKG__

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import kotlin.concurrent.thread

/** مفاتيح بيتي على شاشة الموبايل: الدوسة بتبعت الأمر لسيرفر MQTT على طول */
class BaytiWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) = refresh(ctx)

    override fun onReceive(ctx: Context, i: Intent) {
        super.onReceive(ctx, i)
        if (i.action != TAP) return
        val n = i.getIntExtra("n", -1)
        val cfg = config(ctx) ?: return
        val b = cfg.optJSONArray("b")?.optJSONObject(n) ?: return
        val pending = goAsync()
        refresh(ctx, n, "…")
        thread {
            val ok = try {
                val a = b.optJSONArray("m") ?: JSONArray()
                val msgs = (0 until a.length()).map { k -> arrayOf(a.getJSONArray(k).getString(0), a.getJSONArray(k).getString(1)) }
                MqttLite.publish(cfg.getString("host"), cfg.getInt("port"), cfg.getBoolean("tls"), cfg.optString("user"), cfg.optString("pass"), msgs)
                true
            } catch (_: Exception) { false }
            refresh(ctx, n, if (ok) "✓ تم" else "مفيش اتصال")
            Handler(Looper.getMainLooper()).postDelayed({ refresh(ctx); pending.finish() }, 1200)
        }
    }

    companion object {
        private const val TAP = "com.smartnode.WIDGET_TAP"
        private val KEYS = intArrayOf(R.id.w0, R.id.w1, R.id.w2, R.id.w3)

        private fun config(ctx: Context): JSONObject? = try {
            JSONObject(ctx.getSharedPreferences("bayti_widget", Context.MODE_PRIVATE).getString("json", "") ?: "")
        } catch (_: Exception) { null }

        fun save(ctx: Context, json: String) {
            ctx.getSharedPreferences("bayti_widget", Context.MODE_PRIVATE).edit().putString("json", json).apply()
            refresh(ctx)
        }

        fun refresh(ctx: Context, active: Int = -1, text: String = "") {
            val m = AppWidgetManager.getInstance(ctx) ?: return
            val ids = m.getAppWidgetIds(ComponentName(ctx, BaytiWidget::class.java))
            if (ids.isEmpty()) return
            val a = config(ctx)?.optJSONArray("b")
            val v = RemoteViews(ctx.packageName, R.layout.bayti_widget)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
            for (n in KEYS.indices) {
                val b = a?.optJSONObject(n)
                if (b == null) {
                    v.setViewVisibility(KEYS[n], if (n == 0) View.VISIBLE else View.GONE)
                    if (n == 0) {
                        v.setTextViewText(KEYS[0], "اختار المفاتيح من بيتي")
                        if (open != null) v.setOnClickPendingIntent(KEYS[0], PendingIntent.getActivity(ctx, 90, open, flags))
                    }
                    continue
                }
                v.setViewVisibility(KEYS[n], View.VISIBLE)
                v.setTextViewText(KEYS[n], if (n == active) text else b.optString("n"))
                val i = Intent(ctx, BaytiWidget::class.java).setAction(TAP).putExtra("n", n).setData(Uri.parse("bayti://w/$n"))
                v.setOnClickPendingIntent(KEYS[n], PendingIntent.getBroadcast(ctx, n, i, flags))
            }
            m.updateAppWidget(ids, v)
        }
    }
}
