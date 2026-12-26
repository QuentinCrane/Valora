package com.valora.assets;

import java.util.Map;
import java.util.Set;

/** Keeps aliases usable only when they identify a single archive file. */
final class ArchiveMediaMappings {
    private ArchiveMediaMappings() {}

    static void putUnique(Map<String, String> mappings, Set<String> ambiguous,
                          String key, String value) {
        if (key == null || key.isEmpty() || value == null) return;
        if (ambiguous.contains(key)) return;
        String previous = mappings.get(key);
        if (previous != null && !previous.equals(value)) {
            mappings.remove(key);
            ambiguous.add(key);
        } else {
            mappings.put(key, value);
        }
    }
}
