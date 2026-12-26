package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertTrue;

import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;

import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

public class ArchiveRestorePathsTest {
    @Rule public final TemporaryFolder temporary = new TemporaryFolder();

    @Test
    public void concurrentRestoresReserveIndependentFiles() throws Exception {
        File media = new File(temporary.getRoot(), "media");
        ExecutorService workers = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<File> first = workers.submit(() -> {
                start.await();
                return ArchiveRestorePaths.reserve(media, "cutout_cover.png");
            });
            Future<File> second = workers.submit(() -> {
                start.await();
                return ArchiveRestorePaths.reserve(media, "cutout_cover.png");
            });
            start.countDown();
            File one = first.get();
            File two = second.get();
            assertNotEquals(one.getAbsolutePath(), two.getAbsolutePath());
            Files.write(one.toPath(), "first".getBytes(StandardCharsets.UTF_8));
            Files.write(two.toPath(), "second".getBytes(StandardCharsets.UTF_8));
            assertEquals("first", Files.readString(one.toPath(), StandardCharsets.UTF_8));
            assertEquals("second", Files.readString(two.toPath(), StandardCharsets.UTF_8));
            assertTrue(one.getName().contains("cutout_cover.png"));
        } finally {
            workers.shutdownNow();
        }
    }

    @Test
    public void longNamesKeepTheirStartAndExtension() throws Exception {
        String name = "cutout_" + "x".repeat(230) + ".png";
        File file = ArchiveRestorePaths.reserve(temporary.getRoot(), name);
        assertTrue(file.isFile());
        assertTrue(file.getName().contains("cutout_"));
        assertTrue(file.getName().endsWith(".png"));
    }
}
