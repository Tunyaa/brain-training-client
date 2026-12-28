package dev.tunyaa.fractionlab;

import android.app.Activity;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.os.*;
import android.view.*;
import android.widget.*;
import com.google.android.gms.tasks.Tasks;
import com.google.mlkit.common.model.*;
import com.google.mlkit.vision.digitalink.recognition.*;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.*;
import static dev.tunyaa.fractionlab.Reader.Stroke;
import static android.os.SystemClock.elapsedRealtime;

public final class MainActivity extends Activity {
    static final int PINE=0xff195748, DARK=0xff193931, PAPER=0xfff6f5ef;
    final ExecutorService worker=Executors.newSingleThreadExecutor();
    final Handler handler=new Handler(Looper.getMainLooper());
    DigitalInkRecognizer model;
    Series series=new Series();
    LinearLayout root;
    Pad pad;
    TextView clock;
    boolean paused, waiting;
    int reviewIndex;

    int dp(float v) { return Math.round(v*getResources().getDisplayMetrics().density); }
    @Override public void onCreate(Bundle b) {
        super.onCreate(b);
        root=new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackgroundColor(PAPER);
        root.setOnApplyWindowInsetsListener((v,i)->{
            v.setPadding(dp(16)+i.getSystemWindowInsetLeft(),dp(12)+i.getSystemWindowInsetTop(),
                dp(16)+i.getSystemWindowInsetRight(),dp(12)+i.getSystemWindowInsetBottom());
            return i;
        });
        setContentView(root);
        prepare(false);
    }
    GradientDrawable box(int color) {
        GradientDrawable bg=new GradientDrawable();
        bg.setColor(color);
        bg.setCornerRadius(dp(16));
        return bg;
    }
    TextView label(String s,int size) {
        TextView v=new TextView(this);
        v.setText(s);
        v.setTextSize(size);
        v.setGravity(Gravity.CENTER);
        v.setTextColor(DARK);
        v.setPadding(0,dp(4),0,dp(4));
        return v;
    }
    Button button(String s,Runnable action) {
        Button b=new Button(this);
        b.setText(s);
        b.setAllCaps(false);
        b.setTextColor(Color.WHITE);
        b.setBackground(box(PINE));
        b.setPadding(dp(10),0,dp(10),0);
        b.setOnClickListener(v->action.run());
        return b;
    }
    void row(View... views) {
        LinearLayout l=new LinearLayout(this);
        for (View v:views) {
            LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);
            lp.setMargins(dp(3),dp(5),dp(3),dp(3));
            l.addView(v,lp);
        }
        root.addView(l,-1,-2);
    }
    void prepare(boolean download) {
        root.removeAllViews();
        root.addView(label("MindKata · Дроби",28));
        root.addView(label(download?"Загрузка модели…":"Проверка модели…",16));
        worker.execute(()->{
            try {
                DigitalInkRecognitionModel m=DigitalInkRecognitionModel.builder(
                    DigitalInkRecognitionModelIdentifier.EN_US).build();
                RemoteModelManager manager=RemoteModelManager.getInstance();
                if (download) Tasks.await(manager.download(m,new DownloadConditions.Builder().build()),120,TimeUnit.SECONDS);
                if (!Tasks.await(manager.isModelDownloaded(m),10,TimeUnit.SECONDS)) {
                    runOnUiThread(()->retry("Для первой загрузки нужен интернет"));
                    return;
                }
                model=DigitalInkRecognition.getClient(DigitalInkRecognizerOptions.builder(m).build());
                runOnUiThread(this::home);
            } catch (Exception ex) {
                runOnUiThread(()->retry("Модель недоступна. Проверьте сеть"));
            }
        });
    }
    void retry(String msg) {
        root.removeAllViews();
        root.addView(label(msg,18));
        row(button("Загрузить модель",()->prepare(true)));
    }
    void home() {
        root.removeAllViews();
        root.addView(label("Модель готова · можно без сети",15));
        root.addView(label("Дроби",36));
        root.addView(sample("1 3/4",34));
        root.addView(label("Перепишите 13 образцов обычным темпом, затем те же 13 быстро.\n\nПишите пальцем. Черту проведите отдельным штрихом. В конце каждого круга повторите даже неполные записи.",17));
        row(button("Начать серию",this::write));
    }
    View sample(String s,int size) {
        if (!s.contains("/")) return label(s,size);
        LinearLayout line=new LinearLayout(this);
        line.setGravity(Gravity.CENTER);
        String[] parts=s.split("[ /]",-1);
        if (parts.length==3) line.addView(label(parts[0]+" ",size));
        LinearLayout stack=new LinearLayout(this);
        stack.setOrientation(LinearLayout.VERTICAL);
        stack.setGravity(Gravity.CENTER);
        stack.addView(label(" "+parts[parts.length-2]+" ",size));
        View bar=new View(this);
        bar.setBackgroundColor(DARK);
        stack.addView(bar,-1,dp(2));
        stack.addView(label(parts[parts.length-1],size));
        line.addView(stack);
        return line;
    }
    final Runnable tick=new Runnable() {
        public void run() {
            if (series.since<0) return;
            clock.setText(String.format(java.util.Locale.ROOT,"%.1f с",series.time(elapsedRealtime())/1000.0));
            handler.postDelayed(this,100);
        }
    };
    void write() {
        paused=false;
        root.removeAllViews();
        int n=series.rows.size();
        clock=label("",16);
        row(clock,button("Пауза",this::pause));
        root.addView(label(series.correcting>=0?"Исправление № "+(series.correcting+1):
            (n+1)+" / 26   ·   "+(n<13?"Обычный темп":"Быстрый темп"),17));
        String target=series.prompt();
        root.addView(sample(target,38),new LinearLayout.LayoutParams(-1,0,1));
        root.addView(label(Series.issue(target).isEmpty()?"Перепишите образец":"Контроль · повторите как есть",15));
        if (pad==null) pad=new Pad();
        root.addView(pad,new LinearLayout.LayoutParams(-1,0,1));
        row(button("Очистить",()->{ if (pad!=null && pad.active==null) pad.reset(); }),
            button("Далее",this::submit));
        series.start(elapsedRealtime());
        tick.run();
    }
    void pause() {
        if (series.since<0) return;
        series.stop(elapsedRealtime());
        handler.removeCallbacks(tick);
        paused=true;
        root.removeAllViews();
        root.addView(label("Пауза",28));
        row(button("Продолжить",this::write));
    }
    @Override protected void onPause() { pause(); super.onPause(); }
    @Override public void onBackPressed() {
        if (series.since>=0) pause();
        else if (paused) write();
        else if (!waiting && series.rows.isEmpty()) super.onBackPressed();
    }
    String digits(List<Stroke> strokes) throws Exception {
        Ink.Builder ink=Ink.builder();
        for (Stroke s:strokes) {
            Ink.Stroke.Builder part=Ink.Stroke.builder();
            for (float[] p:s.points) part.addPoint(Ink.Point.create(p[0],p[1]));
            ink.addStroke(part.build());
        }
        var result=Tasks.await(model.recognize(ink.build()),15,TimeUnit.SECONDS);
        for (var candidate:result.getCandidates()) {
            String s=candidate.getText().replaceAll("[\\s\\p{Z}]","");
            if (s.matches("[0-9]+")) return s;
        }
        throw new IllegalArgumentException("No digit candidate");
    }
    void submit() {
        if (pad==null || pad.active!=null || paused) return;
        List<Stroke> ink=pad.ink;
        int id=series.submit(ink,elapsedRealtime());
        if (id<0) return;
        pad=null;
        handler.removeCallbacks(tick);
        if (series.since>=0) write();
        else {
            waiting=true;
            root.removeAllViews();
            root.addView(label("Завершаем проверку…",20));
        }
        worker.execute(()->{
            long start=elapsedRealtime();
            String result;
            try { result=Reader.read(ink,this::digits); }
            catch (Exception ex) { result="?"; }
            String text=result;
            long duration=elapsedRealtime()-start;
            runOnUiThread(()->{
                if (isDestroyed()) return;
                series.finish(id,text,duration);
                if (waiting && series.ready()) {
                    waiting=false;
                    review();
                }
            });
        });
    }
    void review() {
        root.removeAllViews();
        Series.Entry e=series.rows.get(reviewIndex);
        root.addView(label("Разбор   "+(reviewIndex+1)+" / "+series.rows.size(),19));
        row(label("Образец",14),label("Прочитано",14));
        row(sample(e.expected,24),sample(e.result,24));
        Pad preview=new Pad();
        preview.ink=e.ink;
        preview.preview=true;
        root.addView(preview,new LinearLayout.LayoutParams(-1,0,1));
        String issue=Series.issue(e.result);
        String status=e.expected.equals(e.result)?"Точно":Series.equal(e.expected,e.result)?"Равно, другая форма":"Расхождение";
        root.addView(label(status+" · "+e.ms+" мс"+(issue.isEmpty()?"":" · "+issue),15));
        CheckBox mark=new CheckBox(this);
        mark.setText("Ошибка распознавания");
        mark.setChecked(e.flagged);
        mark.setOnCheckedChangeListener((b,v)->{e.flagged=v;review();});
        root.addView(mark);
        if (!e.flagged && !issue.isEmpty() && !e.result.equals("?")) {
            row(button("Подтверждаю · переписать",()->{
                series.correcting=e.id;
                reviewIndex=series.rows.size();
                write();
            }));
        }
        Button back=button("Назад",()->{reviewIndex--;review();});
        back.setEnabled(reviewIndex>0);
        back.setAlpha(reviewIndex>0?1:.4f);
        row(back,button(reviewIndex+1==series.rows.size()?"Итоги":"Вперёд",()->{
            if (reviewIndex+1==series.rows.size()) summary();
            else {reviewIndex++;review();}
        }));
        row(button("К отчёту",this::summary));
    }
    void summary() {
        root.removeAllViews();
        String report=series.report();
        ScrollView scroll=new ScrollView(this);
        TextView body=label(report,15);
        body.setGravity(Gravity.START);
        scroll.addView(body);
        root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        row(button("Скопировать отчёт",()->{
            getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("MindKata",report));
            Toast.makeText(this,"Отчёт скопирован",Toast.LENGTH_SHORT).show();
        }));
        row(button("К разбору",this::review),button("Завершить",()->{
            series.clear();
            series=new Series();
            reviewIndex=0;
            home();
        }));
    }
    @Override protected void onDestroy() {
        handler.removeCallbacks(tick);
        worker.shutdownNow();
        if (model!=null) model.close();
        super.onDestroy();
    }
    final class Pad extends View {
        List<Stroke> ink=new ArrayList<>();
        Stroke active;
        boolean preview;
        final Paint pen=new Paint(Paint.ANTI_ALIAS_FLAG);
        Pad() {
            super(MainActivity.this);
            setBackground(box(Color.WHITE));
            pen.setColor(PINE);
            pen.setStrokeCap(Paint.Cap.ROUND);
            pen.setStrokeWidth(dp(4));
        }
        void reset() { ink.clear(); invalidate(); }
        @Override public boolean onTouchEvent(MotionEvent event) {
            if (preview) return false;
            int action=event.getActionMasked();
            if (action==MotionEvent.ACTION_DOWN) {
                active=new Stroke();
                ink.add(active);
            }
            if (active==null) return true;
            if (action==MotionEvent.ACTION_CANCEL) {
                ink.remove(active);
                active=null;
            } else if (action==MotionEvent.ACTION_POINTER_UP && event.getActionIndex()==0) {
                active=null;
            } else {
                for (int i=0;i<event.getHistorySize();i++)
                    active.add(event.getHistoricalX(i),event.getHistoricalY(i));
                active.add(event.getX(),event.getY());
                if (action==MotionEvent.ACTION_UP) active=null;
            }
            invalidate();
            return true;
        }
        @Override protected void onDraw(Canvas canvas) {
            if (preview && !ink.isEmpty()) {
                RectF bounds=new RectF();
                for (Stroke s:ink) bounds.union(s.left,s.top,s.right+1,s.bottom+1);
                bounds.inset(-dp(8),-dp(8));
                Matrix m=new Matrix();
                m.setRectToRect(bounds,new RectF(0,0,getWidth(),getHeight()),Matrix.ScaleToFit.CENTER);
                canvas.concat(m);
            }
            for (Stroke s:ink) {
                float[] prev=s.points.get(0);
                for (float[] p:s.points) {
                    canvas.drawLine(prev[0],prev[1],p[0],p[1],pen);
                    prev=p;
                }
            }
        }
    }
}
