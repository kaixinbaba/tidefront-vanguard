import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/** Recognize the current screen on the disposable Android test device. */
class AndroidScreen {
    interface ColorTest {
        boolean matches(int r, int g, int b);
    }

    static final ColorTest GOLD = (r, g, b) -> r > 210 && g > 145 && g < 245 && b < 130;
    final BufferedImage image;
    final double zoom, left, top;

    AndroidScreen(BufferedImage image) {
        this.image = image;
        zoom = Math.min(image.getWidth() / 1280.0, image.getHeight() / 800.0);
        left = (image.getWidth() - 1280 * zoom) / 2;
        top = (image.getHeight() - 800 * zoom) / 2;
    }

    double coverage(int x, int y, int w, int h, ColorTest test) {
        int total = 0;
        int count = 0;
        for (int v = y; v < y + h; v += 3) {
            for (int u = x; u < x + w; u += 3) {
                int rgb = image.getRGB((int) (left + u * zoom), (int) (top + v * zoom));
                if (test.matches((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)) count++;
                total++;
            }
        }
        return (double) count / total;
    }

    // These coordinates are in the same 1280 x 800 space as the in-game hitboxes.
    void state(String name, int x, int y) {
        System.out.printf("%s %d %d%n", name, Math.round(left + x * zoom), Math.round(top + y * zoom));
    }

    void detect() {
        if (image.getWidth() <= image.getHeight()) {
            state("loading", 0, 0);
        } else if (coverage(250, 8, 730, 345, (r,g,b) -> Math.min(r, Math.min(g,b)) > 213) > 0.75
                && coverage(980, 345, 91, 63, (r,g,b) -> b > 105 && b > r * 1.3) > 0.55) {
            // Pixel 5, API 35, first full-screen tutorial and its blue "Got it" button.
            state("tutorial", 1028, 385);
        } else if (coverage(860, 162, 350, 46, GOLD) > 0.55) {
            state("title", 1025, 184);
        } else if (coverage(780, 640, 420, 46, GOLD) > 0.60) {
            state("setup", 994, 664);
        } else if (coverage(10, 10, 376, 71, (r,g,b) -> r > 110 && r > 1.6*g && r > 1.5*b) > 0.4
                && coverage(125, 135, 690, 515, (r,g,b) -> g > 85 && g > r && g > b) > 0.11) {
            state("battle", 0, 0);
        } else {
            state("loading", 0, 0);
        }
    }

    public static void main(String[] args) throws Exception {
        new AndroidScreen(ImageIO.read(new File(args[0]))).detect();
    }
}
