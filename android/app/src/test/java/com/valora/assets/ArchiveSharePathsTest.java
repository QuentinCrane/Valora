package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertThrows;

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

public class ArchiveSharePathsTest {
    @Rule public final TemporaryFolder temporary = new TemporaryFolder();

    @Test
    public void repeatedSharesKeepEarlierFileIntact() throws Exception {
        File first = ArchiveSharePaths.reserve(temporary.getRoot(), "valora_backup.zip");
        Files.write(first.toPath(), "first".getBytes(StandardCharsets.UTF_8));
        File second = ArchiveSharePaths.reserve(temporary.getRoot(), "valora_backup.zip");
        Files.write(second.toPath(), "second".getBytes(StandardCharsets.UTF_8));

        assertNotEquals(first.getAbsolutePath(), second.getAbsolutePath());
        assertEquals("valora_backup.zip", first.getName());
        assertEquals("valora_backup.zip", second.getName());
        assertEquals("first", Files.readString(first.toPath(), StandardCharsets.UTF_8));
        assertEquals("second", Files.readString(second.toPath(), StandardCharsets.UTF_8));
    }

    @Test
    public void concurrentSharesReserveDifferentDirectories() throws Exception {
        ExecutorService workers = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<File> first = workers.submit(() -> {
                start.await();
                return ArchiveSharePaths.reserve(temporary.getRoot(), "same.zip");
            });
            Future<File> second = workers.submit(() -> {
                start.await();
                return ArchiveSharePaths.reserve(temporary.getRoot(), "same.zip");
            });
            start.countDown();
            assertNotEquals(first.get().getAbsolutePath(), second.get().getAbsolutePath());
        } finally {
            workers.shutdownNow();
        }
    }

    @Test
    public void missingMediaCannotBeSilentlyOmitted() throws Exception {
        File missing = new File(temporary.getRoot(), "missing.png");
        assertThrows(ArchiveSharePaths.MissingMediaException.class,
                () -> ArchiveSharePaths.requireMediaFile(missing));
        File existing = temporary.newFile("present.png");
        ArchiveSharePaths.requireMediaFile(existing);
    }
}
