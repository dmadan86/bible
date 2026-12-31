package app.waves.bible

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * The verse of the day on the home screen. The app leaves the verses of the
 * coming weeks here, so that the widget changes without the app being opened.
 */
class DailyWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            TURN, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> refresh(context)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        manager.updateAppWidget(ids, views(context))
        waitForTurn(context)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(turn(context))
    }

    companion object {
        const val VERSE = "app.waves.bible.VERSE"
        private const val TURN = "app.waves.bible.DAILY_WIDGET_TURN"
        private const val STORE = "daily_widget"
        private const val VERSES = "verses"

        /** When the verse changes, as in lib/moments/moments.dart. */
        private val turns = listOf(4, 18)

        fun keep(context: Context, verses: String) {
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .edit().putString(VERSES, verses).apply()
            refresh(context)
        }

        private fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, DailyWidget::class.java))
            if (ids.isEmpty()) return
            manager.updateAppWidget(ids, views(context))
            waitForTurn(context)
        }

        private fun views(context: Context): RemoteViews {
            val now = Calendar.getInstance()
            val views = RemoteViews(context.packageName, R.layout.daily_widget)
            val evening = now[Calendar.HOUR_OF_DAY] !in turns[0] until turns[1]
            views.setImageViewResource(
                R.id.widget_picture,
                if (evening) R.drawable.widget_evening else R.drawable.widget_morning,
            )
            val verse = verseAt(context, now, evening)
            views.setTextViewText(
                R.id.widget_label,
                verse?.getString("label") ?: context.getString(R.string.widget_name),
            )
            views.setTextViewText(
                R.id.widget_text,
                verse?.getString("text") ?: context.getString(R.string.widget_empty),
            )
            views.setTextViewText(R.id.widget_place, verse?.getString("place") ?: "")
            views.setOnClickPendingIntent(
                android.R.id.background,
                open(context, verse?.getString("verse")),
            )
            views.setViewVisibility(
                R.id.widget_share,
                if (verse == null) View.GONE else View.VISIBLE,
            )
            if (verse != null) {
                views.setOnClickPendingIntent(
                    R.id.widget_share,
                    share(context, verse.getString("share")),
                )
            }
            return views
        }

        /** The verses are in order. Each begins at a time on the wall clock. */
        private fun verseAt(context: Context, now: Calendar, evening: Boolean): JSONObject? {
            val kept = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .getString(VERSES, null) ?: return null
            return try {
                val list = JSONArray(kept)
                val verses = List(list.length()) { list.getJSONObject(it) }
                val time = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.ROOT).format(now.time)
                verses.lastOrNull { it.getString("from") <= time && time < it.getString("until") }
                    ?: again(verses, now, evening)
            } catch (_: JSONException) {
                null
            }
        }

        /** The app was not opened for weeks. Its verses start over. */
        private fun again(verses: List<JSONObject>, now: Calendar, evening: Boolean): JSONObject? {
            // Those of special days belong to their day.
            val some = verses.filter {
                it.getBoolean("evening") == evening && !it.getBoolean("special")
            }
            if (some.isEmpty()) return null
            val day = now.clone() as Calendar
            // The small hours are part of the night before.
            day.add(Calendar.HOUR_OF_DAY, -turns[0])
            return some[(day[Calendar.YEAR] * 366 + day[Calendar.DAY_OF_YEAR]) % some.size]
        }

        private fun open(context: Context, verse: String?): PendingIntent =
            PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .setAction(VERSE)
                    .putExtra(VERSE, verse)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        private fun share(context: Context, text: String): PendingIntent =
            PendingIntent.getActivity(
                context,
                1,
                Intent.createChooser(
                    Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, text),
                    null,
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        private fun turn(context: Context): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, DailyWidget::class.java).setAction(TURN),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        /** May come some minutes late, but needs no permission and wakes nothing. */
        private fun waitForTurn(context: Context) {
            val now = Calendar.getInstance()
            val next = (turns + (turns[0] + 24)).map { hour ->
                (now.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    add(Calendar.DAY_OF_YEAR, hour / 24)
                    set(Calendar.HOUR_OF_DAY, hour % 24)
                }
            }.first { it.after(now) }
            context.getSystemService(AlarmManager::class.java)
                .set(AlarmManager.RTC, next.timeInMillis, turn(context))
        }
    }
}
