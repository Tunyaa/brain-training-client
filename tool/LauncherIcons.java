import java.awt.Color;
import java.awt.Image;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import javax.imageio.ImageIO;

// Build launcher resources from the original D4 tile without bundling the
// sixteen-option design sheet in the Flutter application.
class LauncherIcons {
    public static void main(String[] args) throws IOException {
        Path res = Path.of(args[0]);
        BufferedImage sheet = ImageIO.read(Path.of("assets/6.png").toFile());
        if (sheet.getWidth() != 1254 || sheet.getHeight() != 1254) {
            throw new IOException("Unexpected D4 source sheet dimensions");
        }
        BufferedImage mark = sheet.getSubimage(952, 965, 256, 256);
        var sizes = Map.of("mdpi", 48, "hdpi", 72, "xhdpi", 96, "xxhdpi", 144, "xxxhdpi", 192);
        for (var entry : sizes.entrySet()) {
            Path dir = Files.createDirectories(res.resolve("mipmap-" + entry.getKey()));
            int size = entry.getValue();
            writeIcon(mark, size, size, dir.resolve("ic_launcher.png"));
        }

        // Center D4 within the safe area of a 108 dp adaptive icon. This also
        // keeps the red sun inside circular launcher masks.
        Path drawable = Files.createDirectories(res.resolve("drawable-nodpi"));
        writeIcon(mark, 512, 256, drawable.resolve("mindkata_d4.png"));
        Path adaptive = Files.createDirectories(res.resolve("mipmap-anydpi-v26"));
        Files.writeString(adaptive.resolve("ic_launcher.xml"), """
                <adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
                    <background android:drawable="@android:color/white" />
                    <foreground android:drawable="@drawable/mindkata_d4" />
                </adaptive-icon>
                """);
    }

    private static void writeIcon(BufferedImage mark, int size, int width, Path path) throws IOException {
        var icon = new BufferedImage(size, size, BufferedImage.TYPE_INT_RGB);
        var canvas = icon.createGraphics();
        int inset = (size - width) / 2;
        canvas.setColor(Color.WHITE);
        canvas.fillRect(0, 0, size, size);
        canvas.drawImage(mark.getScaledInstance(width, width, Image.SCALE_AREA_AVERAGING), inset, inset, null);
        canvas.dispose();
        ImageIO.write(icon, "png", path.toFile());
    }
}
