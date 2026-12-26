package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertThrows;

import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;
import org.junit.Rule;
import org.junit.rules.TemporaryFolder;

import java.io.File;
import java.io.IOException;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

public class ArchiveMediaRewriterTest {
    @Rule public final TemporaryFolder temporary = new TemporaryFolder();

    @Test
    public void rewritesMediaFieldsWithoutChangingNotes() throws Exception {
        String old = "file:///old/cover.png";
        String replacement = "file:///new/cover.png";
        String note = "Original file was " + old;
        JSONObject asset = new JSONObject().put("iconValue", old).put("note", note);
        String json = new JSONObject().put("assets", new JSONArray().put(asset)).toString();
        Map<String, String> map = new HashMap<>();
        map.put(old, replacement);

        JSONObject result = new JSONObject(ArchiveMediaRewriter.rewrite(json, map));

        JSONObject restored = result.getJSONArray("assets").getJSONObject(0);
        assertEquals(replacement, restored.getString("iconValue"));
        assertEquals(note, restored.getString("note"));
    }

    @Test
    public void resolvesEncodedPathsInsideSnapshotPayloads() throws Exception {
        String old = "file:///old/cover%20v1.png";
        String replacement = "file:///new/cover.png";
        JSONObject snapshot = new JSONObject().put("assets", new JSONArray().put(
                new JSONObject().put("iconValue", old)));
        String json = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", snapshot.toString()))).toString();
        Map<String, String> map = new HashMap<>();
        map.put("/old/cover v1.png", replacement);

        JSONObject result = new JSONObject(ArchiveMediaRewriter.rewrite(json, map));
        JSONObject restoredSnapshot = new JSONObject(result.getJSONArray("snapshots")
                .getJSONObject(0).getString("payload"));
        assertEquals(replacement, restoredSnapshot.getJSONArray("assets")
                .getJSONObject(0).getString("iconValue"));
    }

    @Test
    public void rewritesNestedSnapshotPathsAcrossBothRestoreStages() throws Exception {
        String old = "file:///old/cover%20v1.png";
        String staged = "file:///staging/cover.png";
        String committed = "file:///media/cover.png";
        JSONObject snapshot = new JSONObject().put("assets", new JSONArray().put(
                new JSONObject().put("emoji", old).put("note", "Keep " + old)));
        String json = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", snapshot.toString()))).toString();
        Map<String, String> first = new HashMap<>();
        first.put("/old/cover v1.png", staged);
        Map<String, String> second = new HashMap<>();
        second.put(staged, committed);

        JSONObject result = new JSONObject(ArchiveMediaRewriter.rewrite(
                ArchiveMediaRewriter.rewrite(json, first), second));
        JSONObject restored = new JSONObject(result.getJSONArray("snapshots")
                .getJSONObject(0).getString("payload")).getJSONArray("assets").getJSONObject(0);
        assertEquals(committed, restored.getString("emoji"));
        assertEquals("Keep " + old, restored.getString("note"));
    }

    @Test
    public void validatesMediaReferencedOnlyBySnapshots() throws Exception {
        File mediaRoot = temporary.newFolder("media");
        File existing = new File(mediaRoot, "present image.png");
        assertEquals(true, existing.createNewFile());
        String existingUri = "file://" + existing.toURI().getRawPath();
        JSONObject valid = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", new JSONObject().put("assets", new JSONArray().put(
                        new JSONObject().put("iconValue", existingUri))).toString())));
        ArchiveMediaRewriter.validate(valid, mediaRoot);

        File missing = new File(mediaRoot, "missing.png");
        String missingUri = "file://" + missing.toURI().getRawPath();
        JSONObject invalid = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", new JSONObject().put("wishes", new JSONArray().put(
                        new JSONObject().put("emoji", missingUri))).toString())));
        assertThrows(IOException.class, () -> ArchiveMediaRewriter.validate(invalid, mediaRoot));
    }

    @Test
    public void rewritesAndValidatesMediaWithSurroundingWhitespace() throws Exception {
        File mediaRoot = temporary.newFolder("whitespace_media");
        File restoredFile = new File(mediaRoot, "restored.png");
        assertEquals(true, restoredFile.createNewFile());
        String replacement = "file://" + restoredFile.toURI().getRawPath();
        String old = "file:///old/cover.png";
        JSONObject asset = new JSONObject().put("iconValue", "\u00a0 " + old + " \u00a0");
        String json = new JSONObject().put("assets", new JSONArray().put(asset)).toString();
        Map<String, String> map = new HashMap<>();
        map.put(old, replacement);

        JSONObject restored = new JSONObject(ArchiveMediaRewriter.rewrite(json, map));
        assertEquals(replacement, restored.getJSONArray("assets").getJSONObject(0)
                .getString("iconValue"));
        ArchiveMediaRewriter.validate(restored, mediaRoot);

        JSONObject missing = new JSONObject().put("assets", new JSONArray().put(
                new JSONObject().put("iconValue", "\u00a0 file:///missing/cover.png \u00a0")));
        assertThrows(IOException.class, () -> ArchiveMediaRewriter.validate(missing, mediaRoot));
    }

    @Test
    public void ignoresLegacyEmojiWhenCurrentIconValueIsPresent() throws Exception {
        File mediaRoot = temporary.newFolder("legacy_media");
        JSONObject asset = new JSONObject().put("iconValue", "📦")
                .put("emoji", "file:///old/unused.png");
        String json = new JSONObject().put("assets", new JSONArray().put(asset)).toString();
        Map<String, String> map = new HashMap<>();
        map.put("file:///old/unused.png", "file:///new/unrelated.png");

        JSONObject restored = new JSONObject(ArchiveMediaRewriter.rewrite(json, map));
        assertEquals("file:///old/unused.png", restored.getJSONArray("assets")
                .getJSONObject(0).getString("emoji"));
        ArchiveMediaRewriter.validate(restored, mediaRoot);
    }

    @Test
    public void ambiguousLegacyBasenamesCannotSelectTheWrongImage() throws Exception {
        File mediaRoot = temporary.newFolder("ambiguous_media");
        File first = new File(mediaRoot, "first.png");
        File second = new File(mediaRoot, "second.png");
        assertEquals(true, first.createNewFile());
        assertEquals(true, second.createNewFile());
        String firstUri = "file://" + first.toURI().getRawPath();
        String secondUri = "file://" + second.toURI().getRawPath();
        Map<String, String> map = new HashMap<>();
        Set<String> ambiguous = new HashSet<>();
        ArchiveMediaMappings.putUnique(map, ambiguous, "shared.png", firstUri);
        ArchiveMediaMappings.putUnique(map, ambiguous, "shared.png", secondUri);
        // Repeating a manifest alias must not undo a known collision.
        ArchiveMediaMappings.putUnique(map, ambiguous, "shared.png", firstUri);
        assertNull(map.get("shared.png"));

        JSONObject payload = new JSONObject().put("assets", new JSONArray().put(
                new JSONObject().put("iconValue", "file:///old/shared.png")));
        JSONObject ambiguousResult = new JSONObject(ArchiveMediaRewriter.rewrite(payload.toString(), map));
        assertThrows(IOException.class, () -> ArchiveMediaRewriter.validate(ambiguousResult, mediaRoot));

        ArchiveMediaMappings.putUnique(map, ambiguous, "/old/shared.png", firstUri);
        JSONObject resolvedResult = new JSONObject(ArchiveMediaRewriter.rewrite(payload.toString(), map));
        assertEquals(firstUri, resolvedResult.getJSONArray("assets").getJSONObject(0)
                .getString("iconValue"));
        ArchiveMediaRewriter.validate(resolvedResult, mediaRoot);
    }
}
