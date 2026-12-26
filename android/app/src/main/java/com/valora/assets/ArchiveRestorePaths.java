package com.valora.assets;

import java.io.File;
import java.io.IOException;

/** Reserves a separate destination for each restored media file. */
final class ArchiveRestorePaths {
    private ArchiveRestorePaths() {}

    static File reserve(File mediaDirectory, String originalName) throws IOException {
        if (!mediaDirectory.isDirectory() && !mediaDirectory.mkdirs()
                && !mediaDirectory.isDirectory()) {
            throw new IOException("Could not create media directory");
        }
        String name = originalName == null ? "" : originalName.replaceAll("[^a-zA-Z0-9._-]", "_");
        if (name.trim().isEmpty()) name = "media";
        if (name.length() > 180) {
            name = name.substring(0, 156) + name.substring(name.length() - 24);
        }
        return File.createTempFile("restored_", "_" + name, mediaDirectory);
    }
}
