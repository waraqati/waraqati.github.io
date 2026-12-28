package com.waraqati.exams;

import android.content.SharedPreferences;
import android.net.Uri;
import android.util.Base64;
import android.util.Log;

import com.google.androidbrowserhelper.trusted.LauncherActivity;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.zip.GZIPOutputStream;

/**
 * يفتح الموقع بشاشة كاملة.
 *
 * من ثبّت هذه النسخة فوق النسخة القديمة لا يفقد أوراقه: تُسلَّم إلى الموقع في
 * آخر الرابط بعد #، وهذا الجزء لا يُرسل إلى أي خادم. الموقع يأخذها مرة واحدة.
 */
public class MainActivity extends LauncherActivity {
    private static final String OLD = "FlutterSharedPreferences";
    private static final String PREFIX = "flutter.waraqati_exams.";
    private static final String[] KEPT = {
        "paper.", "template.", "last_school", "last_teacher", "last_grade", "last_style"
    };

    /** أكبر رابط آمن بين تطبيقين. */
    private static final int LARGEST = 100_000;

    /** نعيد التسليم مرات، فقد يفشل أول فتح بلا إنترنت. */
    private static final int TIMES = 6;

    @Override
    protected Uri getLaunchingUrl() {
        Uri url = super.getLaunchingUrl();
        if (url.getFragment() != null) return url;
        SharedPreferences shell = getSharedPreferences("shell2", MODE_PRIVATE);
        int sent = shell.getInt("sent", 0);
        if (sent >= TIMES) return url;
        String papers = oldPapers();
        shell.edit().putInt("sent", papers == null ? TIMES : sent + 1).apply();
        return papers == null
                ? url
                : url.buildUpon().encodedFragment("restore=" + papers).build();
    }

    private String oldPapers() {
        Map<String, ?> all = getSharedPreferences(OLD, MODE_PRIVATE).getAll();
        try {
            JSONObject kept = new JSONObject();
            boolean papers = false;
            String packed = null;
            // الإعدادات القصيرة أولاً، ثم الأوراق ما دام الرابط يتسع.
            for (int i = KEPT.length - 1; i >= 0; i--) {
                for (Map.Entry<String, ?> entry : all.entrySet()) {
                    if (!entry.getKey().startsWith(PREFIX + KEPT[i])
                            || !(entry.getValue() instanceof String)) continue;
                    kept.put(entry.getKey(), entry.getValue());
                    String next = pack(kept);
                    if (next.length() > LARGEST) {
                        kept.remove(entry.getKey());
                        continue;
                    }
                    packed = next;
                    papers |= i < 2;
                }
            }
            return papers ? packed : null;
        } catch (JSONException | IOException error) {
            Log.w("waraqati", "old papers not read", error);
            return null;
        }
    }

    private static String pack(JSONObject json) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (GZIPOutputStream gzip = new GZIPOutputStream(out)) {
            gzip.write(json.toString().getBytes(StandardCharsets.UTF_8));
        }
        return Base64.encodeToString(
                out.toByteArray(), Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING);
    }
}
