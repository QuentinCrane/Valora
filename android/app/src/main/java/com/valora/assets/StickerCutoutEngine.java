package com.valora.assets;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.BlurMaskFilter;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.SystemClock;

import com.google.android.gms.tasks.Task;
import com.google.android.gms.tasks.Tasks;
import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.segmentation.subject.Subject;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmentation;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmentationResult;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenter;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.FloatBuffer;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

final class StickerCutoutEngine {
    private static final Semaphore MODEL_SLOT = new Semaphore(1);
    private final Context context;
    private final File output;

    StickerCutoutEngine(Context context, File output) {
        this.context = context;
        this.output = output;
    }

    static final class Config {
        final String mode;
        final int maxSide;
        final int maxCandidates;
        final float[] thresholds;

        Config(String mode, int maxSide, int maxCandidates, float... thresholds) {
            this.mode = mode;
            this.maxSide = maxSide;
            this.maxCandidates = maxCandidates;
            this.thresholds = thresholds;
        }

        static Config forMode(String mode) {
            if ("compact".equals(mode)) return new Config(mode, 960, 2, .48f, .60f);
            if ("quality".equals(mode)) return new Config(mode, 1600, 4, .32f, .46f, .60f, .72f);
            if ("hqExperimental".equals(mode)) return new Config(mode, 1920, 6, .24f, .34f, .44f, .54f, .64f, .74f);
            return new Config("balanced", 1280, 3, .38f, .46f, .58f);
        }
    }

    private static final class StickerCandidate {
        String uri;
        String label;
        String engine;
        double score;
        int width;
        int height;

        JSONObject toJson() throws Exception {
            return new JSONObject().put("uri", uri).put("label", label).put("engine", engine)
                    .put("score", Double.isNaN(score) ? JSONObject.NULL : score)
                    .put("width", width).put("height", height);
        }
    }

    JSONObject runLocal(Uri uri, Config config) throws Exception {
        Bitmap source = decode(uri, Math.min(config.maxSide, 960));
        try {
            StickerCandidate candidate = generateHeuristicCandidate(source,
                    context.getString(R.string.sticker_label_fallback), "Heuristic");
            return result(candidate == null ? Collections.emptyList() : Collections.singletonList(candidate));
        } finally {
            source.recycle();
        }
    }

    // Called only by the secondary process. The slot stays occupied while a
    // timed-out native task still owns its input, even if the service rebinds.
    JSONObject runModel(Uri uri, Config config, long deadline) throws Exception {
        if (!MODEL_SLOT.tryAcquire()) throw new IOException("model_busy");
        Bitmap source = null;
        SubjectSegmenter segmenter = null;
        Task<SubjectSegmentationResult> inference = null;
        SubjectSegmentationResult segmentation = null;
        boolean handedOff = false;
        try {
            source = decode(uri, config.maxSide);
            SubjectSegmenterOptions.Builder options = new SubjectSegmenterOptions.Builder()
                    .enableForegroundConfidenceMask();
            if (config.maxCandidates > 2) {
                options.enableMultipleSubjects(new SubjectSegmenterOptions.SubjectResultOptions.Builder()
                        .enableSubjectBitmap().build());
            }
            segmenter = SubjectSegmentation.getClient(options.build());
            Tasks.await(segmenter.getInitTask(), remaining(deadline), TimeUnit.MILLISECONDS);
            checkCancelled();
            inference = segmenter.process(InputImage.fromBitmap(source, 0));
            segmentation = Tasks.await(inference, remaining(deadline), TimeUnit.MILLISECONDS);
            return buildModelResult(source, segmentation, config);
        } finally {
            if (segmentation == null && inference != null) {
                final SubjectSegmenter pendingSegmenter = segmenter;
                final Bitmap input = source;
                inference.addOnCompleteListener(Runnable::run, completed -> {
                    try {
                        if (completed.isSuccessful()) recycleSubjects(completed.getResult(), input);
                    } finally {
                        releaseModel(pendingSegmenter, input);
                    }
                });
                handedOff = true;
            }
            if (!handedOff) {
                try {
                    recycleSubjects(segmentation, source);
                } finally {
                    releaseModel(segmenter, source);
                }
            }
        }
    }

    private static void releaseModel(SubjectSegmenter segmenter, Bitmap source) {
        try {
            if (segmenter != null) segmenter.close();
        } finally {
            if (source != null) source.recycle();
            MODEL_SLOT.release();
        }
    }

    private static void recycleSubjects(SubjectSegmentationResult result, Bitmap source) {
        if (result == null || result.getSubjects() == null) return;
        for (Subject subject : result.getSubjects()) {
            Bitmap bitmap = subject.getBitmap();
            if (bitmap != null && bitmap != source && !bitmap.isRecycled()) bitmap.recycle();
        }
    }

    private static long remaining(long deadline) throws TimeoutException {
        long timeLeft = deadline - SystemClock.elapsedRealtime();
        if (timeLeft <= 0) throw new TimeoutException();
        return timeLeft;
    }

    private JSONObject buildModelResult(Bitmap source, SubjectSegmentationResult result, Config config)
            throws Exception {
        List<StickerCandidate> candidates = new ArrayList<>();
        FloatBuffer confidence = result.getForegroundConfidenceMask();
        int w = source.getWidth();
        int h = source.getHeight();
        if (confidence != null && confidence.limit() >= w * h) {
            int[] pixels = new int[w * h];
            source.getPixels(pixels, 0, w, 0, 0, w, h);
            boolean[] mask = new boolean[w * h];
            int[] labels = {R.string.sticker_label_conservative, R.string.sticker_label_balanced,
                    R.string.sticker_label_strong, R.string.sticker_label_fine};
            for (int i = 0; i < config.thresholds.length; i++) {
                checkCancelled();
                float threshold = config.thresholds[i];
                for (int p = 0; p < mask.length; p++) mask[p] = confidence.get(p) >= threshold;
                int label = Math.round(i * (labels.length - 1f) / (config.thresholds.length - 1));
                StickerCandidate candidate = buildMaskStickerCandidate(source, pixels, mask,
                        context.getString(labels[label]), "ML Kit");
                if (candidate != null) candidates.add(candidate);
            }
        }

        List<Subject> individual = new ArrayList<>();
        List<Subject> subjects = result.getSubjects();
        if (subjects != null && subjects.size() > 1) {
            for (Subject subject : subjects) {
                if (subject.getBitmap() != null) individual.add(subject);
            }
            individual.sort((a, b) -> Long.compare((long) b.getWidth() * b.getHeight(),
                    (long) a.getWidth() * a.getHeight()));
        }
        int count = Math.min(individual.size(), config.maxCandidates - 1);
        List<StickerCandidate> selected = deduplicateStickerCandidates(candidates, config.maxCandidates - count);
        for (int index = 0; index < count; index++) {
            StickerCandidate candidate = writeCandidate(individual.get(index).getBitmap(),
                    context.getString(R.string.sticker_label_subject, index + 1), "ML Kit", Double.NaN);
            selected.add(Math.min(index + 1, selected.size()), candidate);
        }
        return result(selected);
    }

    private static JSONObject result(List<StickerCandidate> candidates) throws Exception {
        JSONArray items = new JSONArray();
        for (StickerCandidate candidate : candidates) items.put(candidate.toJson());
        return new JSONObject().put("candidates", items)
                .put("selectedUri", candidates.isEmpty() ? "" : candidates.get(0).uri);
    }

    private StickerCandidate writeCandidate(Bitmap bitmap, String label, String engine, double score)
            throws Exception {
        checkCancelled();
        File path = File.createTempFile("cutout_", ".png", output);
        boolean written = false;
        try {
            try (FileOutputStream buffer = new FileOutputStream(path)) {
                if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, buffer)) {
                    throw new IOException("Unable to encode sticker");
                }
            }
            checkCancelled();
            StickerCandidate candidate = new StickerCandidate();
            candidate.uri = Uri.fromFile(path).toString();
            candidate.label = label;
            candidate.engine = engine;
            candidate.score = score;
            candidate.width = bitmap.getWidth();
            candidate.height = bitmap.getHeight();
            written = true;
            return candidate;
        } finally {
            if (!written) path.delete();
        }
    }

    private Bitmap decode(Uri uri, int maxSide) throws Exception {
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        try (InputStream input = context.getContentResolver().openInputStream(uri)) {
            if (input == null) throw new IOException("Image cannot be opened");
            BitmapFactory.decodeStream(input, null, bounds);
        }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw new IOException("Invalid image");
        checkCancelled();
        int sample = 1;
        int largest = Math.max(bounds.outWidth, bounds.outHeight);
        while (largest / sample > maxSide) sample *= 2;
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inPreferredConfig = Bitmap.Config.ARGB_8888;
        options.inSampleSize = sample;
        try (InputStream input = context.getContentResolver().openInputStream(uri)) {
            Bitmap decoded = BitmapFactory.decodeStream(input, null, options);
            if (decoded == null) throw new IOException("Invalid image");
            return applyExifOrientation(uri, decoded);
        }
    }

    private Bitmap applyExifOrientation(Uri uri, Bitmap decoded) {
        try (InputStream stream = context.getContentResolver().openInputStream(uri)) {
            if (stream == null) return decoded;
            int orientation = new ExifInterface(stream).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
            Matrix matrix = new Matrix();
            switch (orientation) {
                case ExifInterface.ORIENTATION_ROTATE_90: matrix.postRotate(90); break;
                case ExifInterface.ORIENTATION_ROTATE_180: matrix.postRotate(180); break;
                case ExifInterface.ORIENTATION_ROTATE_270: matrix.postRotate(270); break;
                case ExifInterface.ORIENTATION_FLIP_HORIZONTAL: matrix.postScale(-1, 1); break;
                case ExifInterface.ORIENTATION_FLIP_VERTICAL: matrix.postScale(1, -1); break;
                case ExifInterface.ORIENTATION_TRANSPOSE:
                    matrix.postRotate(90);
                    matrix.postScale(-1, 1);
                    break;
                case ExifInterface.ORIENTATION_TRANSVERSE:
                    matrix.postRotate(270);
                    matrix.postScale(-1, 1);
                    break;
                default: return decoded;
            }
            Bitmap oriented = Bitmap.createBitmap(decoded, 0, 0, decoded.getWidth(), decoded.getHeight(), matrix, true);
            if (oriented != decoded) decoded.recycle();
            return oriented;
        } catch (IOException | IllegalArgumentException ignored) {
            return decoded;
        }
    }

    static void checkCancelled() throws InterruptedException {
        if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
    }

    private StickerCandidate generateHeuristicCandidate(Bitmap source, String label, String engine) throws Exception {
        checkCancelled();
        int w = source.getWidth();
        int h = source.getHeight();
        int[] pixels = new int[w * h];
        source.getPixels(pixels, 0, w, 0, 0, w, h);
        BorderStats stats = collectBorderStats(pixels, w, h);
        float[] gradient = sobelGradient(pixels, w, h);
        double threshold = clamp(46.0 + stats.stdDev * 0.85, 50.0, 112.0);
        boolean[] background = floodBackgroundMask(pixels, w, h, stats, gradient, threshold);
        boolean[] foreground = new boolean[w * h];
        for (int i = 0; i < foreground.length; i++) foreground[i] = !background[i] && Color.alpha(pixels[i]) > 8;
        return buildMaskStickerCandidate(source, pixels, foreground, label, engine);
    }

    private StickerCandidate buildMaskStickerCandidate(Bitmap source, int[] srcPixels, boolean[] mask, String label, String engine) throws Exception {
        checkCancelled();
        int w = source.getWidth();
        int h = source.getHeight();
        boolean[] foreground = refineForegroundMask(mask, w, h);
        foreground = keepMeaningfulComponents(foreground, w, h);
        foreground = closeMask(foreground, w, h, 2);
        foreground = featherBoundary(foreground, w, h);
        double ratio = maskRatio(foreground);
        if (ratio < 0.018 || ratio > 0.96) return null;
        Bitmap sticker = renderStickerBitmap(srcPixels, foreground, w, h);
        Bitmap trimmed = trimTransparent(sticker, 4);
        try {
            return writeCandidate(trimmed, label, engine, computeMaskScore(foreground, w, h, ratio));
        } finally {
            trimmed.recycle();
        }
    }

    private double computeMaskScore(boolean[] mask, int w, int h, double ratio) {
        double targetArea = 0.36;
        double areaScore = 1.0 - Math.min(1.0, Math.abs(ratio - targetArea) / targetArea);
        int edgeCount = 0;
        int fgCount = 0;
        int touching = 0;
        int centerCount = 0;
        int cx0 = w / 4, cx1 = (w * 3) / 4, cy0 = h / 4, cy1 = (h * 3) / 4;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!mask[idx]) continue;
                fgCount++;
                if (x == 0 || y == 0 || x == w - 1 || y == h - 1) touching++;
                if (x >= cx0 && x <= cx1 && y >= cy0 && y <= cy1) centerCount++;
                if (hasBackgroundNeighbor(mask, w, h, x, y)) edgeCount++;
            }
        }
        double touchPenalty = fgCount == 0 ? 1.0 : Math.min(1.0, touching / (double)Math.max(1, fgCount) * 20.0);
        double centerScore = fgCount == 0 ? 0 : Math.min(1.0, centerCount / (double)Math.max(1, fgCount) * 2.4);
        double edgeScore = fgCount == 0 ? 0 : 1.0 - Math.min(1.0, edgeCount / (double)Math.max(1, fgCount) * 0.9);
        return clamp(areaScore * 0.42 + centerScore * 0.28 + edgeScore * 0.18 + (1.0 - touchPenalty) * 0.12, 0.0, 0.99);
    }

    private List<StickerCandidate> deduplicateStickerCandidates(List<StickerCandidate> candidates, int maxCandidates) {
        List<StickerCandidate> out = new ArrayList<>();
        candidates.removeAll(Collections.singleton(null));
        candidates.sort((a, b) -> Double.compare(b.score, a.score));
        for (StickerCandidate item : candidates) {
            if (item == null || item.uri == null || item.uri.trim().isEmpty()) continue;
            boolean duplicate = false;
            for (StickerCandidate kept : out) {
                if (Math.abs(kept.score - item.score) < 0.02 && Math.abs(kept.width - item.width) < 24 && Math.abs(kept.height - item.height) < 24) {
                    duplicate = true;
                    break;
                }
            }
            if (!duplicate && out.size() < maxCandidates) {
                out.add(item);
            } else {
                // These temporary candidates were never exposed to the picker.
                new File(Uri.parse(item.uri).getPath()).delete();
            }
        }
        return out;
    }

    private static final class BorderStats {
        int r;
        int g;
        int b;
        int luma;
        double stdDev;
    }

    private BorderStats collectBorderStats(int[] pixels, int w, int h) {
        int step = Math.max(1, Math.min(w, h) / 160);
        long r = 0, g = 0, b = 0, lum = 0, count = 0;
        for (int x = 0; x < w; x += step) {
            int c1 = pixels[x];
            int c2 = pixels[(h - 1) * w + x];
            r += Color.red(c1) + Color.red(c2);
            g += Color.green(c1) + Color.green(c2);
            b += Color.blue(c1) + Color.blue(c2);
            lum += luma(c1) + luma(c2);
            count += 2;
        }
        for (int y = 0; y < h; y += step) {
            int c1 = pixels[y * w];
            int c2 = pixels[y * w + (w - 1)];
            r += Color.red(c1) + Color.red(c2);
            g += Color.green(c1) + Color.green(c2);
            b += Color.blue(c1) + Color.blue(c2);
            lum += luma(c1) + luma(c2);
            count += 2;
        }
        BorderStats stats = new BorderStats();
        if (count <= 0) {
            stats.r = 255; stats.g = 255; stats.b = 255; stats.luma = 255; stats.stdDev = 18.0;
            return stats;
        }
        stats.r = (int)(r / count);
        stats.g = (int)(g / count);
        stats.b = (int)(b / count);
        stats.luma = (int)(lum / count);

        double variance = 0.0;
        long varianceCount = 0;
        for (int x = 0; x < w; x += step) {
            variance += sq(colorDistance(pixels[x], stats));
            variance += sq(colorDistance(pixels[(h - 1) * w + x], stats));
            varianceCount += 2;
        }
        for (int y = 0; y < h; y += step) {
            variance += sq(colorDistance(pixels[y * w], stats));
            variance += sq(colorDistance(pixels[y * w + (w - 1)], stats));
            varianceCount += 2;
        }
        stats.stdDev = Math.sqrt(variance / Math.max(1, varianceCount));
        return stats;
    }

    private float[] sobelGradient(int[] pixels, int w, int h) {
        int[] gray = new int[w * h];
        for (int i = 0; i < pixels.length; i++) gray[i] = luma(pixels[i]);
        float[] grad = new float[w * h];
        for (int y = 1; y < h - 1; y++) {
            int row = y * w;
            for (int x = 1; x < w - 1; x++) {
                int idx = row + x;
                int gx = -gray[idx - w - 1] + gray[idx - w + 1]
                        - 2 * gray[idx - 1] + 2 * gray[idx + 1]
                        - gray[idx + w - 1] + gray[idx + w + 1];
                int gy = -gray[idx - w - 1] - 2 * gray[idx - w] - gray[idx - w + 1]
                        + gray[idx + w - 1] + 2 * gray[idx + w] + gray[idx + w + 1];
                grad[idx] = (float)Math.min(255.0, Math.sqrt(gx * gx + gy * gy) / 4.0);
            }
        }
        return grad;
    }

    private boolean[] floodBackgroundMask(int[] pixels, int w, int h, BorderStats stats, float[] gradient, double threshold) {
        int n = w * h;
        boolean[] bg = new boolean[n];
        int[] queue = new int[n];
        int head = 0;
        int tail = 0;
        for (int x = 0; x < w; x++) {
            tail = enqueueIfBackground(0 * w + x, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
            tail = enqueueIfBackground((h - 1) * w + x, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
        }
        for (int y = 0; y < h; y++) {
            tail = enqueueIfBackground(y * w, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
            tail = enqueueIfBackground(y * w + (w - 1), pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
        }
        while (head < tail) {
            int idx = queue[head++];
            int x = idx % w;
            int y = idx / w;
            if (x > 0) tail = enqueueIfBackground(idx - 1, pixels, bg, queue, tail, stats, gradient, threshold);
            if (x < w - 1) tail = enqueueIfBackground(idx + 1, pixels, bg, queue, tail, stats, gradient, threshold);
            if (y > 0) tail = enqueueIfBackground(idx - w, pixels, bg, queue, tail, stats, gradient, threshold);
            if (y < h - 1) tail = enqueueIfBackground(idx + w, pixels, bg, queue, tail, stats, gradient, threshold);
        }
        return bg;
    }

    private int enqueueIfBackground(int idx, int[] pixels, boolean[] bg, int[] queue, int tail, BorderStats stats, float[] gradient, double threshold) {
        if (idx < 0 || idx >= pixels.length || bg[idx]) return tail;
        if (isEdgeAwareBackground(pixels[idx], stats, gradient[idx], threshold)) {
            bg[idx] = true;
            if (tail < queue.length) queue[tail++] = idx;
        }
        return tail;
    }

    private boolean isEdgeAwareBackground(int color, BorderStats stats, float gradient, double threshold) {
        if (Color.alpha(color) < 12) return true;
        double colorDist = colorDistance(color, stats);
        int lum = luma(color);
        double lumaDist = Math.abs(lum - stats.luma) * 0.62;
        double edgePenalty = Math.max(0.0, gradient - 18.0) * 0.55;
        double score = colorDist * 0.76 + lumaDist + edgePenalty;
        return score < threshold;
    }


    private double maskRatio(boolean[] mask) {
        int count = 0;
        for (boolean v : mask) if (v) count++;
        return count / (double)Math.max(1, mask.length);
    }

    private boolean[] refineForegroundMask(boolean[] fg, int w, int h) {
        boolean[] current = Arrays.copyOf(fg, fg.length);
        for (int pass = 0; pass < 2; pass++) {
            boolean[] next = Arrays.copyOf(current, current.length);
            for (int y = 1; y < h - 1; y++) {
                for (int x = 1; x < w - 1; x++) {
                    int idx = y * w + x;
                    int count = foregroundNeighborCount(current, w, x, y);
                    if (current[idx] && count <= 1) next[idx] = false;
                    if (!current[idx] && count >= 7) next[idx] = true;
                }
            }
            current = next;
        }
        return current;
    }


    private boolean[] keepMeaningfulComponents(boolean[] fg, int w, int h) {
        int n = w * h;
        int[] labels = new int[n];
        int[] queue = new int[n];
        int label = 0;
        int bestLabel = 0;
        double bestScore = -1;
        int centerX = w / 2;
        int centerY = h / 2;
        int minArea = Math.max(18, n / 1800);
        int[] areas = new int[Math.max(64, n / 64)];

        for (int i = 0; i < n; i++) {
            if (!fg[i] || labels[i] != 0) continue;
            label++;
            if (label >= areas.length) areas = Arrays.copyOf(areas, areas.length * 2);
            int head = 0, tail = 0;
            queue[tail++] = i;
            labels[i] = label;
            int area = 0;
            long sx = 0, sy = 0;
            while (head < tail) {
                int idx = queue[head++];
                area++;
                int x = idx % w;
                int y = idx / w;
                sx += x;
                sy += y;
                if (x > 0) tail = enqueueComponent(idx - 1, label, fg, labels, queue, tail);
                if (x < w - 1) tail = enqueueComponent(idx + 1, label, fg, labels, queue, tail);
                if (y > 0) tail = enqueueComponent(idx - w, label, fg, labels, queue, tail);
                if (y < h - 1) tail = enqueueComponent(idx + w, label, fg, labels, queue, tail);
            }
            areas[label] = area;
            double cx = sx / (double)Math.max(1, area);
            double cy = sy / (double)Math.max(1, area);
            double centerDistance = Math.hypot((cx - centerX) / Math.max(1.0, w), (cy - centerY) / Math.max(1.0, h));
            double score = area * (1.0 - Math.min(0.82, centerDistance));
            if (area >= minArea && score > bestScore) {
                bestScore = score;
                bestLabel = label;
            }
        }

        if (bestLabel == 0) return fg;
        boolean[] out = new boolean[n];
        int bestArea = areas[bestLabel];
        for (int i = 0; i < n; i++) {
            int lab = labels[i];
            if (lab == bestLabel || (lab > 0 && areas[lab] >= bestArea * 0.16 && areas[lab] >= minArea * 3)) {
                out[i] = true;
            }
        }
        return out;
    }

    private int enqueueComponent(int idx, int label, boolean[] fg, int[] labels, int[] queue, int tail) {
        if (idx < 0 || idx >= fg.length || !fg[idx] || labels[idx] != 0) return tail;
        labels[idx] = label;
        if (tail < queue.length) queue[tail++] = idx;
        return tail;
    }

    private boolean[] closeMask(boolean[] fg, int w, int h, int radius) {
        boolean[] dilated = Arrays.copyOf(fg, fg.length);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (fg[idx]) continue;
                boolean near = false;
                for (int yy = Math.max(0, y - radius); yy <= Math.min(h - 1, y + radius) && !near; yy++) {
                    for (int xx = Math.max(0, x - radius); xx <= Math.min(w - 1, x + radius); xx++) {
                        if (fg[yy * w + xx]) { near = true; break; }
                    }
                }
                if (near) dilated[idx] = true;
            }
        }
        boolean[] eroded = Arrays.copyOf(dilated, dilated.length);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!dilated[idx]) continue;
                boolean all = true;
                for (int yy = Math.max(0, y - radius); yy <= Math.min(h - 1, y + radius) && all; yy++) {
                    for (int xx = Math.max(0, x - radius); xx <= Math.min(w - 1, x + radius); xx++) {
                        if (!dilated[yy * w + xx]) { all = false; break; }
                    }
                }
                eroded[idx] = all;
            }
        }
        return eroded;
    }

    private boolean[] featherBoundary(boolean[] fg, int w, int h) {
        // 這裡仍返回布林 mask，真正的半透明邊緣在 renderStickerBitmap 中根據鄰域動態減淡。
        // 單獨保留這個函式是為了後續如果要接入 TFLite alpha matting，可以只替換這裡。
        return fg;
    }

    private int foregroundNeighborCount(boolean[] fg, int w, int x, int y) {
        int count = 0;
        int base = y * w + x;
        if (fg[base - w - 1]) count++;
        if (fg[base - w]) count++;
        if (fg[base - w + 1]) count++;
        if (fg[base - 1]) count++;
        if (fg[base + 1]) count++;
        if (fg[base + w - 1]) count++;
        if (fg[base + w]) count++;
        if (fg[base + w + 1]) count++;
        return count;
    }

    private Bitmap renderStickerBitmap(int[] pixels, boolean[] fg, int w, int h) {
        int stroke = Math.max(10, Math.min(24, Math.min(w, h) / 54));
        int padding = stroke * 3;
        int ow = w + padding * 2;
        int oh = h + padding * 2;

        Bitmap foreground = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Bitmap maskWhite = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Bitmap maskBlue = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        int[] fgPixels = new int[w * h];
        int[] whitePixels = new int[w * h];
        int[] bluePixels = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!fg[idx]) continue;
                int a = hasBackgroundNeighbor(fg, w, h, x, y) ? 236 : 255;
                int c = pixels[idx];
                fgPixels[idx] = Color.argb(Math.min(a, Color.alpha(c)), Color.red(c), Color.green(c), Color.blue(c));
                whitePixels[idx] = Color.argb(255, 255, 255, 255);
                bluePixels[idx] = Color.argb(86, 124, 198, 242);
            }
        }
        foreground.setPixels(fgPixels, 0, w, 0, 0, w, h);
        maskWhite.setPixels(whitePixels, 0, w, 0, 0, w, h);
        maskBlue.setPixels(bluePixels, 0, w, 0, 0, w, h);

        Bitmap out = Bitmap.createBitmap(ow, oh, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(out);

        Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        shadowPaint.setMaskFilter(new BlurMaskFilter(stroke * 1.35f, BlurMaskFilter.Blur.NORMAL));
        canvas.drawBitmap(maskBlue, padding, padding + stroke / 3f, shadowPaint);

        Paint outlinePaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        for (int dy = -stroke; dy <= stroke; dy += Math.max(1, stroke / 5)) {
            for (int dx = -stroke; dx <= stroke; dx += Math.max(1, stroke / 5)) {
                if (dx * dx + dy * dy <= stroke * stroke) {
                    canvas.drawBitmap(maskWhite, padding + dx, padding + dy, outlinePaint);
                }
            }
        }

        Paint foregroundPaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        canvas.drawBitmap(foreground, padding, padding, foregroundPaint);
        foreground.recycle();
        maskWhite.recycle();
        maskBlue.recycle();
        return out;
    }

    private boolean hasBackgroundNeighbor(boolean[] fg, int w, int h, int x, int y) {
        for (int yy = Math.max(0, y - 1); yy <= Math.min(h - 1, y + 1); yy++) {
            for (int xx = Math.max(0, x - 1); xx <= Math.min(w - 1, x + 1); xx++) {
                if (!fg[yy * w + xx]) return true;
            }
        }
        return false;
    }

    private double colorDistance(int color, BorderStats stats) {
        int dr = Color.red(color) - stats.r;
        int dg = Color.green(color) - stats.g;
        int db = Color.blue(color) - stats.b;
        return Math.sqrt(dr * dr * 0.85 + dg * dg * 1.05 + db * db * 1.10);
    }

    private static int luma(int color) {
        return (int)(Color.red(color) * 0.299 + Color.green(color) * 0.587 + Color.blue(color) * 0.114);
    }

    private static double sq(double value) {
        return value * value;
    }

    private static double clamp(double value, double min, double max) {
        return Math.max(min, Math.min(max, value));
    }

    private Bitmap trimTransparent(Bitmap src, int padding) {
        int w = src.getWidth();
        int h = src.getHeight();
        int left = w, top = h, right = 0, bottom = 0;
        int[] pixels = new int[w * h];
        src.getPixels(pixels, 0, w, 0, 0, w, h);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                if (Color.alpha(pixels[y * w + x]) > 8) {
                    if (x < left) left = x;
                    if (x > right) right = x;
                    if (y < top) top = y;
                    if (y > bottom) bottom = y;
                }
            }
        }
        if (right <= left || bottom <= top) return src;
        left = Math.max(0, left - padding);
        top = Math.max(0, top - padding);
        right = Math.min(w - 1, right + padding);
        bottom = Math.min(h - 1, bottom + padding);
        Bitmap cropped = Bitmap.createBitmap(src, left, top, right - left + 1, bottom - top + 1);
        if (cropped != src) src.recycle();
        return cropped;
    }

}
