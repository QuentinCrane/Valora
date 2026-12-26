package com.valora.assets;

import java.io.File;
import java.io.IOException;
import java.util.UUID;

/** Allocates the private cache location used by a shared archive. */
final class ArchiveSharePaths {
    private ArchiveSharePaths() {}

    static final class MissingMediaException extends IOException {
        MissingMediaException() {
            super("An archive media file is missing");
        }
    }

    static void requireMediaFile(File file) throws MissingMediaException {
        if (file == null || !file.isFile()) throw new MissingMediaException();
    }

    static File reserve(File cacheDirectory, String fileName) throws IOException {
        File shareDir = new File(cacheDirectory, "share");
        if (!shareDir.isDirectory() && !shareDir.mkdirs() && !shareDir.isDirectory()) {
            throw new IOException("Could not create archive share directory");
        }
        File operationDir = new File(shareDir, UUID.randomUUID().toString());
        if (!operationDir.mkdir()) {
            throw new IOException("Could not reserve an archive share directory");
        }
        return new File(operationDir, fileName.endsWith(".zip") ? fileName : fileName + ".zip");
    }
}
