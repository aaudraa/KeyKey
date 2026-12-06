package io.github.aaudraa.ornekgiris;

import android.app.Activity;
import android.os.Bundle;
import android.text.InputType;
import android.widget.EditText;
import android.widget.LinearLayout;

/**
 * Eski uygulamalardaki gibi giriş formu (Faz 6 son incelemesi): kullanıcı adı
 * kutusuna `inputType` verilmemiş, Android'in varsayılanı `0x20001` (çok
 * satır). KeyKey burada yine öneri göstermeli.
 */
public class PlainLoginActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setPadding(48, 240, 48, 48);

        EditText username = new EditText(this);
        username.setHint("E-posta");
        username.setContentDescription("duz-kullanici");
        layout.addView(username);

        EditText password = new EditText(this);
        password.setHint("Şifre");
        password.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        password.setContentDescription("duz-parola");
        layout.addView(password);

        setContentView(layout);
    }
}
