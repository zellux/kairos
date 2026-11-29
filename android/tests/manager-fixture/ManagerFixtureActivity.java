package org.kairos.managerfixture;

import android.app.Activity;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.widget.TextView;

/** Disposable app only; the marker must survive its in-place update. */
public final class ManagerFixtureActivity extends Activity {
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        SharedPreferences prefs = getSharedPreferences("fixture", MODE_PRIVATE);
        if (!prefs.contains("marker")) prefs.edit().putString("marker", "preserved-reading-state").commit();
        TextView text = new TextView(this);
        text.setTextSize(24);
        text.setText("Kairos manager fixture\n" + prefs.getString("marker", "missing"));
        setContentView(text);
    }
}
