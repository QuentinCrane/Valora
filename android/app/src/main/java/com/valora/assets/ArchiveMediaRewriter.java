package com.valora.assets;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.IOException;
import java.net.URI;
import java.util.Iterator;
import java.util.Map;

/** Rewrites only media fields, including those inside saved snapshots. */
final class ArchiveMediaRewriter {
    private static final int MAX_SNAPSHOT_DEPTH = 16;
    private static final int MAX_OBJECT_DEPTH = 128;

    private ArchiveMediaRewriter() {}

    static final class MissingMediaException extends IOException {
        MissingMediaException() {
            super("Archive references missing or ambiguous media");
        }
    }

    static String rewrite(String json, Map<String, String> mediaMap) throws JSONException {
        if (json == null || json.isEmpty() || mediaMap == null || mediaMap.isEmpty()) {
            return json == null ? "" : json;
        }
        JSONObject root = new JSONObject(json);
        return rewriteValue(root, mediaMap, 0, 0) ? root.toString() : json;
    }

    static void validate(JSONObject root, File mediaRoot) throws IOException, JSONException {
        validateValue(root, mediaRoot.getCanonicalFile(), 0, 0);
    }

    private static void validateValue(Object value, File mediaRoot, int snapshotDepth,
                                      int objectDepth) throws IOException, JSONException {
        if (objectDepth >= MAX_OBJECT_DEPTH) {
            throw new JSONException("Archive JSON is nested too deeply");
        }
        if (value instanceof JSONObject) {
            JSONObject object = (JSONObject) value;
            Iterator<String> keys = object.keys();
            while (keys.hasNext()) {
                String key = keys.next();
                Object child = object.opt(key);
                if (child instanceof String && isEffectiveMediaField(object, key)) {
                    String raw = trimMediaValue((String) child);
                    if (raw.startsWith("file://") || raw.startsWith("/")) {
                        File file = localFile(raw).getCanonicalFile();
                        if (!file.getPath().startsWith(mediaRoot.getPath() + File.separator)
                                || !file.isFile()) {
                            throw new MissingMediaException();
                        }
                    }
                } else if (child instanceof String && "payload".equalsIgnoreCase(key)) {
                    JSONObject snapshot;
                    try {
                        snapshot = new JSONObject((String) child);
                    } catch (JSONException ignored) {
                        continue;
                    }
                    if (snapshotDepth >= MAX_SNAPSHOT_DEPTH) {
                        throw new JSONException("Archive snapshots are nested too deeply");
                    }
                    validateValue(snapshot, mediaRoot, snapshotDepth + 1, objectDepth + 1);
                } else if (child instanceof JSONObject || child instanceof JSONArray) {
                    validateValue(child, mediaRoot, snapshotDepth, objectDepth + 1);
                }
            }
        } else if (value instanceof JSONArray) {
            JSONArray array = (JSONArray) value;
            for (int i = 0; i < array.length(); i++) {
                Object child = array.opt(i);
                if (child instanceof JSONObject || child instanceof JSONArray) {
                    validateValue(child, mediaRoot, snapshotDepth, objectDepth + 1);
                }
            }
        }
    }

    private static File localFile(String raw) {
        if (raw.startsWith("file://")) {
            try {
                return new File(URI.create(raw));
            } catch (IllegalArgumentException ignored) {
                return new File(raw.substring("file://".length()));
            }
        }
        return new File(raw);
    }

    private static boolean rewriteValue(Object value, Map<String, String> mediaMap,
                                        int snapshotDepth, int objectDepth) throws JSONException {
        if (objectDepth >= MAX_OBJECT_DEPTH) {
            throw new JSONException("Archive JSON is nested too deeply");
        }
        boolean changed = false;
        if (value instanceof JSONObject) {
            JSONObject object = (JSONObject) value;
            Iterator<String> keys = object.keys();
            while (keys.hasNext()) {
                String key = keys.next();
                Object child = object.opt(key);
                if (child instanceof String && isEffectiveMediaField(object, key)) {
                    String resolved = resolve((String) child, mediaMap);
                    if (resolved != null && !resolved.equals(child)) {
                        object.put(key, resolved);
                        changed = true;
                    }
                } else if (child instanceof String && "payload".equalsIgnoreCase(key)) {
                    JSONObject snapshot;
                    try {
                        snapshot = new JSONObject((String) child);
                    } catch (JSONException ignored) {
                        continue;
                    }
                    if (snapshotDepth >= MAX_SNAPSHOT_DEPTH) {
                        throw new JSONException("Archive snapshots are nested too deeply");
                    }
                    if (rewriteValue(snapshot, mediaMap, snapshotDepth + 1, objectDepth + 1)) {
                        object.put(key, snapshot.toString());
                        changed = true;
                    }
                } else if (child instanceof JSONObject || child instanceof JSONArray) {
                    changed |= rewriteValue(child, mediaMap, snapshotDepth, objectDepth + 1);
                }
            }
        } else if (value instanceof JSONArray) {
            JSONArray array = (JSONArray) value;
            for (int i = 0; i < array.length(); i++) {
                Object child = array.opt(i);
                if (child instanceof JSONObject || child instanceof JSONArray) {
                    changed |= rewriteValue(child, mediaMap, snapshotDepth, objectDepth + 1);
                }
            }
        }
        return changed;
    }

    private static String resolve(String raw, Map<String, String> mediaMap) {
        raw = trimMediaValue(raw);
        if (!raw.startsWith("file://") && !raw.startsWith("/")) return null;
        String result = usable(mediaMap.get(raw));
        if (result != null) return result;
        String path = raw;
        if (raw.startsWith("file://")) {
            try {
                path = URI.create(raw).getPath();
            } catch (IllegalArgumentException ignored) {
                path = raw.substring("file://".length());
            }
        }
        if (path == null || path.isEmpty()) return null;
        result = usable(mediaMap.get(path));
        if (result == null) result = usable(mediaMap.get("file://" + path));
        if (result == null) result = usable(mediaMap.get(new File(path).getName()));
        return result;
    }

    private static String usable(String value) {
        return value == null || value.trim().isEmpty() ? null : value;
    }

    private static boolean isEffectiveMediaField(JSONObject object, String key) {
        if ("iconValue".equalsIgnoreCase(key)) return true;
        // The persisted model uses emoji only when iconValue is absent or null.
        return "emoji".equalsIgnoreCase(key)
                && (!object.has("iconValue") || object.isNull("iconValue"));
    }

    private static String trimMediaValue(String value) {
        int first = 0;
        int last = value.length();
        while (first < last && isSpace(value.charAt(first))) first++;
        while (last > first && isSpace(value.charAt(last - 1))) last--;
        return value.substring(first, last);
    }

    private static boolean isSpace(char value) {
        return Character.isWhitespace(value) || Character.isSpaceChar(value) || value == '\uFEFF';
    }
}
