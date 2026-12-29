package dev.tunyaa.inkcheck.brain_training;

import com.google.mlkit.common.model.DownloadConditions;
import com.google.mlkit.common.model.RemoteModelManager;
import com.google.mlkit.vision.digitalink.recognition.*;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import java.util.List;
import java.util.ArrayList;
import java.util.concurrent.*;
import com.google.android.gms.tasks.Tasks;

public final class MainActivity extends FlutterActivity {
    private DigitalInkRecognizer reader;
    private MethodChannel channel;
    private final ExecutorService fractions = Executors.newSingleThreadExecutor();

    private String digits(List<Reader.Stroke> strokes) throws Exception {
        Ink.Builder ink = Ink.builder();
        for (Reader.Stroke line : strokes) {
            Ink.Stroke.Builder part = Ink.Stroke.builder();
            for (float[] p : line.points) part.addPoint(Ink.Point.create(p[0],p[1]));
            ink.addStroke(part.build());
        }
        var result = Tasks.await(reader.recognize(ink.build()), 15, TimeUnit.SECONDS);
        for (var candidate : result.getCandidates()) {
            String s = candidate.getText().replaceAll("[\\s\\p{Z}]", "");
            if (s.matches("[0-9]+")) return s;
        }
        throw new IllegalArgumentException("No numeric candidate");
    }

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        channel = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "mindkata/ink");
        channel.setMethodCallHandler((call, reply) -> {
            try {
                DigitalInkRecognitionModel model = DigitalInkRecognitionModel
                    .builder(DigitalInkRecognitionModelIdentifier.EN_US).build();
                RemoteModelManager manager = RemoteModelManager.getInstance();
                switch (call.method) {
                    case "ready":
                        manager.isModelDownloaded(model).addOnCompleteListener(t ->
                            reply.success(t.isSuccessful() && Boolean.TRUE.equals(t.getResult())));
                        break;
                    case "download":
                        manager.download(model, new DownloadConditions.Builder().build())
                            .addOnCompleteListener(t -> reply.success(t.isSuccessful()));
                        break;
                    case "decimal":
                    case "fraction":
                        if (reader == null) reader = DigitalInkRecognition.getClient(
                            DigitalInkRecognizerOptions.builder(model).build());
                        List<Reader.Stroke> lines = new ArrayList<>();
                        for (Object row : (List<?>) call.arguments) {
                            List<?> points = (List<?>) row;
                            Reader.Stroke line = new Reader.Stroke();
                            for (int i=0; i+1<points.size(); i+=2) {
                                line.add(((Number)points.get(i)).floatValue()*2.7f,
                                    ((Number)points.get(i+1)).floatValue());
                            }
                            if (!line.points.isEmpty()) lines.add(line);
                        }
                        fractions.execute(() -> {
                            String value = call.method.equals("decimal")
                                ? Reader.decimal(lines, this::digits)
                                : Reader.read(lines, this::digits);
                            runOnUiThread(() -> { if (channel != null) reply.success(value); });
                        });
                        break;
                    case "read":
                        if (reader == null) reader = DigitalInkRecognition.getClient(
                            DigitalInkRecognizerOptions.builder(model).build());
                        Ink.Builder ink = Ink.builder();
                        for (Object row : (List<?>) call.arguments) {
                            List<?> points = (List<?>) row;
                            Ink.Stroke.Builder stroke = Ink.Stroke.builder();
                            for (int i=0; i+1<points.size(); i+=2) {
                                float x = ((Number)points.get(i)).floatValue();
                                float y = ((Number)points.get(i+1)).floatValue();
                                stroke.addPoint(Ink.Point.create(x*2.7f,y));
                            }
                            if (points.size()>=2) ink.addStroke(stroke.build());
                        }
                        reader.recognize(ink.build()).addOnCompleteListener(t -> {
                            if (!t.isSuccessful()) {
                                reply.error("read","Recognition failed",null);
                                return;
                            }
                            // The expected answer never crosses the platform channel.
                            for (var c : t.getResult().getCandidates()) {
                                String s = c.getText().replaceAll("[\\s\\p{Z}]", "")
                                    .replaceAll("[−–—‐‑]", "-");
                                if (s.matches("-?[0-9]+")) {
                                    reply.success(s);
                                    return;
                                }
                            }
                            reply.success(null);
                        });
                        break;
                    default: reply.notImplemented();
                }
            } catch (RuntimeException e) {
                reply.error("ink",e.getClass().getSimpleName(),null);
            }
        });
    }

    @Override public void cleanUpFlutterEngine(FlutterEngine engine) {
        if (channel != null) channel.setMethodCallHandler(null);
        fractions.shutdownNow();
        if (reader != null) reader.close();
        reader = null;
        super.cleanUpFlutterEngine(engine);
    }
}
