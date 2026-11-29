package org.kairos.fixture;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.WindowManager;
import android.widget.TextView;

/** Permission-free disposable target for app-list event and recycling tests. */
public final class FixtureActivity extends Activity {
    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN,
                WindowManager.LayoutParams.FLAG_FULLSCREEN);
        TextView view = new TextView(this);
        view.setGravity(Gravity.CENTER);
        view.setTextSize(28);
        view.setTextColor(Color.BLACK);
        view.setBackgroundColor(Color.WHITE);
        view.setText("Kairos test fixture\n" + getIntent().getComponent().getShortClassName());
        setContentView(view);
    }
}
