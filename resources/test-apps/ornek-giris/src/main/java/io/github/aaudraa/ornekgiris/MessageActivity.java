package io.github.aaudraa.ornekgiris;

import android.app.Activity;
import android.os.Bundle;
import android.text.InputType;
import android.widget.EditText;
import android.widget.LinearLayout;

/**
 * Giriş formu olmayan kutular (Faz 6): TikTok'taki gibi çok satırlı mesaj
 * kutusu, Instagram'daki gibi tek satırlı yanıt kutusu ve yalnızca ipucu
 * yazısında "Kullanıcı adı" geçen tek kutu. KeyKey üçünde de öneri
 * göstermemeli.
 */
public class MessageActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setPadding(48, 240, 48, 48);

        EditText message = new EditText(this);
        message.setHint("furkan adlı kullanıcıya mesaj gönder...");
        message.setInputType(InputType.TYPE_CLASS_TEXT
                | InputType.TYPE_TEXT_FLAG_MULTI_LINE
                | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        message.setContentDescription("mesaj");
        layout.addView(message);

        EditText reply = new EditText(this);
        reply.setHint("keykey kullanıcısına yanıt ver");
        reply.setInputType(InputType.TYPE_CLASS_TEXT
                | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                | InputType.TYPE_TEXT_FLAG_AUTO_CORRECT);
        reply.setContentDescription("yanit");
        layout.addView(reply);

        EditText lone = new EditText(this);
        lone.setHint("Kullanıcı adı");
        lone.setInputType(InputType.TYPE_CLASS_TEXT);
        lone.setContentDescription("tek");
        layout.addView(lone);

        setContentView(layout);
    }
}
