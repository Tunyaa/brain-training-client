package dev.tunyaa.inklab;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.os.*;
import android.view.*;
import android.widget.*;
import com.google.mlkit.common.model.DownloadConditions;
import com.google.mlkit.common.model.RemoteModelManager;
import com.google.mlkit.vision.digitalink.recognition.*;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;

public final class MainActivity extends Activity {
    static final int PAPER=0xfff4f7f1, GREEN=0xff205642, MINT=0xffdfedde,
        DARK=0xff182f29, GREY=0xff526860, RED=0xff9b3c2b, WHITE=Color.WHITE;
    final Handler ui = new Handler(Looper.getMainLooper());
    final List<Sample> samples = new ArrayList<>();
    DigitalInkRecognizer reader;
    DigitalInkRecognitionModel model;
    List<String> plan;
    LinearLayout root;
    Button next, clear;
    Pad pad;
    TextView title, number, progress;
    ProgressBar bar;
    int session, pending;
    boolean ready, filter;
    long start, elapsed;

    int dp(int n) { return Math.round(n*getResources().getDisplayMetrics().density); }
    LinearLayout column() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        return l;
    }
    void add(LinearLayout parent, View v, int height, int margin, float weight) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1,height,weight);
        lp.topMargin = dp(margin);
        parent.addView(v,lp);
    }
    void put(LinearLayout parent, View v, int gap) { add(parent,v,-2,gap,0); }
    void fill(LinearLayout parent, View v) { add(parent,v,0,0,1); }
    void rounded(View view,int color) {
        android.graphics.drawable.GradientDrawable bg = new android.graphics.drawable.GradientDrawable();
        bg.setCornerRadius(dp(18));
        bg.setColor(color);
        view.setBackground(bg);
    }
    TextView text(String s,int size,int color) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(size);
        t.setTextColor(color);
        t.setGravity(Gravity.CENTER_VERTICAL);
        if (size>=20) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }
    Button button(String label, boolean main, Runnable action) {
        Button b = new Button(this);
        b.setAllCaps(false);
        b.setText(label);
        b.setTextSize(16);
        b.setTextColor(main?WHITE:GREEN);
        b.setMinHeight(dp(52));
        b.setPadding(dp(8),dp(6),dp(8),dp(6));
        b.setStateListAnimator(null);
        b.setSoundEffectsEnabled(false);
        rounded(b,main?GREEN:MINT);
        b.setOnClickListener(v -> action.run());
        return b;
    }
    LinearLayout row(View left, View right) {
        LinearLayout r = new LinearLayout(this);
        r.setGravity(Gravity.CENTER_VERTICAL);
        r.addView(left,new LinearLayout.LayoutParams(0,-2,1));
        r.addView(new View(this),dp(10),1);
        r.addView(right,new LinearLayout.LayoutParams(0,-2,1));
        return r;
    }
    LinearLayout scroll() {
        ScrollView s = new ScrollView(this);
        LinearLayout content = column();
        s.addView(content);
        fill(root,s);
        return content;
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_SECURE,WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().setStatusBarColor(PAPER);
        getWindow().setNavigationBarColor(GREEN);
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        FrameLayout frame = new FrameLayout(this);
        frame.setBackgroundColor(PAPER);
        frame.setFitsSystemWindows(true);
        root = column();
        root.setPadding(dp(18),dp(14),dp(18),dp(16));
        frame.addView(root);
        setContentView(frame);
        prepare(false);
    }
    void prepare(boolean download) {
        root.removeAllViews();
        put(root,text("MindKata   /   Проверка почерка",18,GREEN),6);
        TextView status = text(download?"Загружаем модель…":"Проверяем модель…",22,DARK);
        fill(root,status);
        try {
            if (model==null) model = DigitalInkRecognitionModel.builder(DigitalInkRecognitionModelIdentifier.EN_US).build();
            RemoteModelManager m = RemoteModelManager.getInstance();
            if (download) {
                m.download(model,new DownloadConditions.Builder().build())
                    .addOnSuccessListener(v -> home(true))
                    .addOnFailureListener(e -> home(false));
            } else {
                m.isModelDownloaded(model).addOnSuccessListener(this::home)
                    .addOnFailureListener(e -> home(false));
            }
        } catch (RuntimeException e) { home(false); }
    }
    void home(boolean available) {
        if (isDestroyed() || isFinishing()) return;
        session++;
        ready = available;
        samples.clear();
        pending = 0;
        plan = null;
        pad = null;
        root.removeAllViews();
        LinearLayout box = scroll();
        put(box,text("MindKata     /     Тест 01",16,GREEN),12);
        put(box,text("Проверка\nпочерка",36,DARK),24);
        put(box,text("Переписывайте числа пальцем или стилусом. После «Далее» сразу появится новое число.",18,GREY),16);
        LinearLayout card = column();
        rounded(card,MINT);
        card.setPadding(dp(18),dp(18),dp(18),dp(18));
        put(card,text(ready?"Модель готова":"Нужна модель",21,GREEN),0);
        put(card,text(ready?"Можно отключить интернет. Сначала пишите как обычно, во второй половине полного теста — быстрее.":"Для первой загрузки нужен интернет. Если загрузка не удалась, проверьте соединение и повторите.",16,DARK),8);
        put(box,card,24);
        put(box,text("Записи хранятся только в памяти до выхода из теста. Результат не влияет на тренировки.",15,GREY),18);
        if (ready) {
            put(root,button("Полный тест · 40 чисел",true,() -> begin(4)),10);
            put(root,button("Короткая проба · 10 чисел",false,() -> begin(1)),10);
        } else put(root,button("Загрузить модель",true,() -> prepare(true)),10);
    }

    void begin(int rounds) {
        if (reader==null) {
            try { reader = DigitalInkRecognition.getClient(DigitalInkRecognizerOptions.builder(model).build()); }
            catch (RuntimeException e) { home(false); return; }
        }
        plan = Trial.sequence(rounds,new Random());
        root.removeAllViews();
        progress = text("",16,GREEN);
        put(root,progress,0);
        bar = new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);
        bar.setMax(plan.size());
        bar.setProgressTintList(android.content.res.ColorStateList.valueOf(GREEN));
        add(root,bar,dp(9),10,0);
        title = text("",17,GREY);
        title.setGravity(Gravity.CENTER);
        put(root,title,12);
        number = text("",62,DARK);
        number.setGravity(Gravity.CENTER);
        number.setSingleLine(true);
        fill(root,number);
        put(root,text("Напишите число",15,GREY),0);
        next = button("Далее",true,this::submit);
        clear = button("Очистить",false,() -> pad.reset());
        pad = new Pad();
        rounded(pad,WHITE);
        add(root,pad,getResources().getDisplayMetrics().heightPixels/3,8,0);
        put(root,row(clear,next),12);
        prompt();
        start = SystemClock.elapsedRealtime();
    }
    void prompt() {
        int i = samples.size();
        progress.setText("MindKata     •     " + (i+1) + " из " + plan.size());
        bar.setProgress(i);
        title.setText(i<20?"Пишите в обычном темпе":"Теперь пишите быстрее");
        number.setText(plan.get(i).replace('-','−'));
        pad.reset();
    }

    static class Sample extends Trial.Entry {
        final Path path;
        final long sent = SystemClock.elapsedRealtime();
        Sample(String target, Path original) { super(target); path = new Path(original); }
    }

    void submit() {
        if (pad==null || pad.drawing || !pad.hasInk || samples.size()>=plan.size()) return;
        int id = session;
        Sample sample = new Sample(plan.get(samples.size()),pad.path);
        Ink ink = pad.ink.build();
        samples.add(sample);
        pending++;
        if (samples.size()==plan.size()) {
            elapsed = sample.sent-start;
            root.removeAllViews();
            pad=null;
            fill(root,text("Заканчиваем проверку…",23,DARK));
        } else prompt();
        // Keep each request tied to the submitted strokes even if callbacks arrive out of order.
        Runnable timeout = () -> accept(id,sample,null,true);
        ui.postDelayed(timeout,15000);
        try {
            reader.recognize(ink).addOnCompleteListener(result -> {
                ui.removeCallbacks(timeout);
                List<String> choices = new ArrayList<>();
                if (result.isSuccessful()) {
                    for (var c: result.getResult().getCandidates()) choices.add(c.getText());
                }
                accept(id,sample,Trial.read(choices),!result.isSuccessful());
            });
        } catch (RuntimeException e) {
            ui.removeCallbacks(timeout);
            accept(id,sample,null,true);
        }
    }
    void accept(int id,Sample item,String value,boolean failure) {
        if (id!=session || item.done || isDestroyed()) return;
        item.finish(value,failure,SystemClock.elapsedRealtime()-item.sent);
        pending--;
        if (pending==0 && samples.size()==plan.size()) {
            filter = false;
            review();
        }
    }

    String report() {
        String s="MindKata · Почерк 0.1\n" + Trial.stats(samples) +
            "\nВвод: " + (elapsed/1000) + " с";
        if (samples.size()==40) {
            for (int j=0;j<2;j++) {
                int n=0;
                for(int i=j*20;i<j*20+20;i++) if(samples.get(i).matches()) n++;
                s += (j==0?"\nОбычный темп: ":"   Быстро: ") + n + "/20";
            }
        }
        return s;
    }
    void copy() {
        StringBuilder s=new StringBuilder(report());
        for (int i=0;i<samples.size();i++) {
            Sample a=samples.get(i);
            s.append("\n№").append(i+1).append("  ").append(a.target).append(" → ")
                .append(label(a)).append("  ").append(a.ms).append(" мс")
                .append(a.waived?" · снято":"");
        }
        ((ClipboardManager)getSystemService(CLIPBOARD_SERVICE))
            .setPrimaryClip(ClipData.newPlainText("MindKata",s.toString()));
        Toast.makeText(this,"Скопировано без рисунков",Toast.LENGTH_SHORT).show();
    }
    String label(Sample a) { return a.failed?"Сбой":a.value==null?"Не распознано":a.value; }
    void review() {
        root.removeAllViews();
        LinearLayout box=scroll();
        put(box,text("Результаты",26,DARK),0);
        TextView stats=text(report(),16,GREEN);
        put(box,stats,10);
        put(box,text("Снимите отметку, если написали верно. Процент совпадений показывает исходный результат модели.",14,GREY),10);
        put(box,button(filter?"Показать все":"Только несовпадения",false,() -> {filter=!filter;review();}),12);
        int shown=0;
        for(int i=0;i<samples.size();i++) {
            Sample a=samples.get(i);
            if(filter && a.matches()) continue;
            shown++;
            LinearLayout card=column();
            rounded(card,WHITE);
            card.setPadding(dp(14),dp(12),dp(14),dp(12));
            put(card,text("№ "+(i+1)+"    Задано: "+a.target+"    ·    "+a.ms+" мс",15,GREY),0);
            add(card,new Thumbnail(a.path),dp(84),4,0);
            put(card,text("Прочитано: "+label(a),19,a.matches()?GREEN:RED),4);
            if(!a.matches()) {
                Button toggle=button(a.waived?"Вернуть отметку":"Написано верно · снять",false,() -> {});
                toggle.setOnClickListener(v -> {
                    a.waived=!a.waived;
                    toggle.setText(a.waived?"Вернуть отметку":"Написано верно · снять");
                    stats.setText(report());
                });
                put(card,toggle,8);
            }
            put(box,card,12);
        }
        if(shown==0) put(box,text("Все числа совпали",18,GREEN),14);
        put(root,row(button("Копировать",true,this::copy),button("Завершить",false,this::leave)),10);
    }
    void leave() {
        new AlertDialog.Builder(this).setTitle("Завершить тест?")
            .setMessage("Все записи и результаты этого теста удалятся.")
            .setNegativeButton("Отмена",null)
            .setPositiveButton("Завершить",(d,w) -> { next=null; clear=null; number=null; title=null; progress=null; bar=null; home(ready); }).show();
    }
    @Override public void onBackPressed() {
        if(plan!=null) leave(); else super.onBackPressed();
    }
    @Override public void onDestroy() {
        session++;
        ui.removeCallbacksAndMessages(null);
        if(reader!=null) reader.close();
        samples.clear();
        super.onDestroy();
    }
    Paint pen(float width) {
        Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
        p.setColor(DARK);
        p.setStrokeWidth(width);
        p.setStyle(Paint.Style.STROKE);
        p.setStrokeCap(Paint.Cap.ROUND);
        p.setStrokeJoin(Paint.Join.ROUND);
        return p;
    }
    final class Thumbnail extends View {
        final Path display = new Path();
        final Path source;
        final Paint paint=pen(dp(3));
        Thumbnail(Path path) { super(MainActivity.this); source=path; }
        @Override protected void onSizeChanged(int w,int h,int oldW,int oldH) {
            RectF bounds=new RectF();
            source.computeBounds(bounds,true);
            bounds.inset(-dp(6),-dp(6));
            Matrix m=new Matrix();
            m.setRectToRect(bounds,new RectF(dp(6),dp(6),w-dp(6),h-dp(6)),Matrix.ScaleToFit.CENTER);
            source.transform(m,display);
        }
        @Override protected void onDraw(Canvas c) { c.drawPath(display,paint); }
    }

    final class Pad extends View {
        final Paint paint=pen(dp(4));
        final Path path=new Path(), current=new Path();
        Ink.Builder ink;
        Ink.Stroke.Builder stroke;
        boolean drawing,hasInk;
        Pad() {
            super(MainActivity.this);
            setContentDescription("Поле для письма");
        }
        void reset() {
            path.reset();
            current.reset();
            ink=Ink.builder();
            drawing=hasInk=false;
            updateButtons();
            invalidate();
        }
        void updateButtons() {
            next.setEnabled(hasInk && !drawing);
            next.setAlpha(next.isEnabled()?1f:0.45f);
            clear.setEnabled(hasInk && !drawing);
        }
        void point(float x,float y,long time) {
            stroke.addPoint(Ink.Point.create(x,y,time));
            current.lineTo(x,y);
        }
        @Override public boolean onTouchEvent(MotionEvent e) {
            int action=e.getActionMasked();
            if(action==MotionEvent.ACTION_DOWN) {
                drawing=true;
                updateButtons();
                stroke=Ink.Stroke.builder();
                current.moveTo(e.getX(),e.getY());
                point(e.getX(),e.getY(),e.getEventTime());
            } else if(action==MotionEvent.ACTION_CANCEL || e.getPointerCount()>1) {
                current.reset();
                drawing=false;
                updateButtons();
            } else if(drawing && (action==MotionEvent.ACTION_MOVE || action==MotionEvent.ACTION_UP)) {
                for(int i=0;i<e.getHistorySize();i++)
                    point(e.getHistoricalX(i),e.getHistoricalY(i),e.getHistoricalEventTime(i));
                point(e.getX(),e.getY(),e.getEventTime());
                if(action==MotionEvent.ACTION_UP) {
                    drawing=false;
                    ink.addStroke(stroke.build());
                    path.addPath(current);
                    current.reset();
                    hasInk=true;
                    updateButtons();
                }
            }
            invalidate();
            return true;
        }
        @Override protected void onDraw(Canvas c) {
            c.drawPath(path,paint);
            c.drawPath(current,paint);
        }
    }
}
