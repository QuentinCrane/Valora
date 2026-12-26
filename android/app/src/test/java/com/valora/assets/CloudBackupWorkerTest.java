package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.assertThrows;

import org.junit.Test;
import org.json.JSONArray;
import org.json.JSONObject;
import androidx.work.ExistingWorkPolicy;
import androidx.work.ListenableWorker;

public class CloudBackupWorkerTest {
    @Test
    public void handledBackupErrorsLeaveQueuedSavesRunnableAndExposeTheirOutcome() {
        for (String state : new String[]{"failed", "conflict"}) {
            ListenableWorker.Result result = CloudBackupWorker.handledFailureResult(state);
            assertTrue(result instanceof ListenableWorker.Result.Success);
            assertEquals(state, ((ListenableWorker.Result.Success) result)
                    .getOutputData().getString("outcome"));
        }
    }

    @Test
    public void offlineBackupsCoalesceWithoutReplacingAnActiveUpload() {
        assertEquals(ExistingWorkPolicy.KEEP, CloudBackupWorker.enqueuePolicy(false, 0, true));
        assertEquals(ExistingWorkPolicy.KEEP, CloudBackupWorker.enqueuePolicy(false, 1, true));
        assertEquals(ExistingWorkPolicy.REPLACE, CloudBackupWorker.enqueuePolicy(false, 50, true));
        assertEquals(ExistingWorkPolicy.APPEND_OR_REPLACE,
                CloudBackupWorker.enqueuePolicy(true, 0, false));
        assertEquals(ExistingWorkPolicy.KEEP, CloudBackupWorker.enqueuePolicy(true, 1, false));
        assertEquals(ExistingWorkPolicy.KEEP, CloudBackupWorker.enqueuePolicy(true, 50, false));
        assertEquals(ExistingWorkPolicy.APPEND_OR_REPLACE,
                CloudBackupWorker.enqueuePolicy(false, 50, false));
    }

    @Test
    public void resolvesRelativeWebDavPathsWithinConfiguredServer() throws Exception {
        assertEquals("https://example.com/dav/folder/backup.json",
                CloudBackupWorker.buildUrl("https://example.com/dav/", "folder/backup.json").toString());
    }

    @Test
    public void rejectsPathsThatCouldRedirectOrEscape() {
        for (String path : new String[]{"https://attacker.example/backup.json",
                "//attacker.example/backup.json", "../backup.json", "%2e%2e/backup.json",
                "folder\\backup.json", "backup.json?redirect=other"}) {
            assertThrows(path, Exception.class,
                    () -> CloudBackupWorker.buildUrl("https://example.com/dav/", path));
        }
    }

    @Test
    public void metadataIsScopedToServerPathAndAccount() throws Exception {
        String original = CloudSyncMetadata.key("webdav", "https://example.com/dav/",
                "backup.json", "alice");
        assertEquals(original, CloudSyncMetadata.key("webdav", "https://example.com/dav/",
                "backup.json", " alice "));
        assertNotEquals(original, CloudSyncMetadata.key("webdav", "https://example.com/dav/",
                "backup.json", "bob"));
        assertNotEquals(original, CloudSyncMetadata.key("webdav", "https://example.com/dav/",
                "other.json", "alice"));
    }

    @Test
    public void lateWorkerCannotReplaceNewerOrClearedMetadata() throws Exception {
        JSONObject oldCursor = new JSONObject().put("remoteEtag", "v1")
                .put("remoteContentHash", "hash1").put("lastDownloadAt", "old");
        CloudSyncMetadata.Snapshot expected = new CloudSyncMetadata.Snapshot(oldCursor, 0);
        JSONObject refreshed = new JSONObject(oldCursor.toString()).put("lastDownloadAt", "new");
        assertTrue(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(refreshed, 0)));
        assertFalse(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(new JSONObject(refreshed.toString())
                        .put("remoteEtag", "v2"), 0)));
        assertFalse(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(new JSONObject(refreshed.toString())
                        .put("remoteContentHash", "hash2"), 0)));
        assertFalse(CloudSyncMetadata.sameCursor(new CloudSyncMetadata.Snapshot(null, 0),
                new CloudSyncMetadata.Snapshot(null, 1)));
        assertTrue(CloudSyncMetadata.sameCursor(new CloudSyncMetadata.Snapshot(null, 0),
                new CloudSyncMetadata.Snapshot(new JSONObject()
                        .put("remoteEtag", JSONObject.NULL)
                        .put("remoteContentHash", JSONObject.NULL), 0)));
    }

    @Test
    public void concurrentMetadataWriteCanMatchTheLegacyDatabaseCursor() throws Exception {
        JSONObject legacy = new JSONObject().put("remoteEtag", "v1")
                .put("remoteContentHash", "hash1");
        CloudSyncMetadata.Snapshot expected = new CloudSyncMetadata.Snapshot(null, 0, legacy);
        assertTrue(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(new JSONObject(legacy.toString())
                        .put("lastDownloadAt", "new"), 0)));
        assertFalse(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(new JSONObject(legacy.toString())
                        .put("remoteEtag", "v2"), 0)));
        assertFalse(CloudSyncMetadata.sameCursor(expected,
                new CloudSyncMetadata.Snapshot(null, 1)));
    }

    @Test
    public void failedOperationRestoresOnlyAnUnchangedClear() throws Exception {
        assertTrue(CloudSyncMetadata.canRestoreCleared(3,
                new CloudSyncMetadata.Snapshot(null, 3)));
        assertFalse(CloudSyncMetadata.canRestoreCleared(3,
                new CloudSyncMetadata.Snapshot(null, 4)));
        assertFalse(CloudSyncMetadata.canRestoreCleared(3,
                new CloudSyncMetadata.Snapshot(new JSONObject()
                        .put("remoteEtag", "newer"), 3)));
    }

    @Test
    public void refusesCredentialsFromADifferentConfiguration() {
        assertTrue(CloudBackupWorker.credentialsMatch(true, "v1", true, "v1"));
        assertFalse(CloudBackupWorker.credentialsMatch(true, "v1", true, "v2"));
        assertFalse(CloudBackupWorker.credentialsMatch(true, null, true, "v2"));
        assertFalse(CloudBackupWorker.credentialsMatch(false, null, true, "v2"));
        assertFalse(CloudBackupWorker.credentialsMatch(true, "v1", false, null));
        assertTrue(CloudBackupWorker.credentialsMatch(true, null, true, null));
        assertTrue(CloudBackupWorker.credentialsMatch(false, null, false, null));
    }

    @Test
    public void detectsCredentialKeysIgnoringCase() {
        assertTrue(CloudBackupWorker.isCredentialKey("PASSWORD"));
        assertTrue(CloudBackupWorker.isCredentialKey("username"));
        assertTrue(CloudBackupWorker.isCredentialKey("Authorization"));
        assertFalse(CloudBackupWorker.isCredentialKey("credentialsStored"));
    }

    @Test
    public void detectsUnmigratedCloudCredentials() throws Exception {
        assertTrue(CloudBackupWorker.hasCredentialKeys(
                new JSONObject().put("username", "old-user").put("password", "old-secret")));
        assertFalse(CloudBackupWorker.hasCredentialKeys(
                new JSONObject().put("credentialsStored", true)));
    }

    @Test
    public void blocksDamagedAndNestedCredentialSnapshots() throws Exception {
        JSONObject safe = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", new JSONObject()
                        .put("note", "password is mentioned in a note").toString())));
        assertFalse(CloudBackupWorker.hasUnsafeSnapshots(safe, 0));

        JSONObject damaged = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", "{\"password\":\"secret\"")));
        assertTrue(CloudBackupWorker.hasUnsafeSnapshots(damaged, 0));

        JSONObject legacy = new JSONObject().put("settings", new JSONObject()
                .put("cloudSync", new JSONObject().put("password", "secret")));
        JSONObject outer = new JSONObject().put("snapshots", new JSONArray().put(
                new JSONObject().put("payload", new JSONObject().put("snapshots", new JSONArray().put(
                        new JSONObject().put("payload", legacy.toString()))).toString())));
        assertTrue(CloudBackupWorker.hasUnsafeSnapshots(outer, 0));
    }

    @Test
    public void unchangedPayloadIsSkippedOnlyWhenRemoteVersionStillMatches() {
        assertTrue(CloudBackupWorker.canSkipUpload("hash", "hash", "v1", 200, "v1"));
        assertFalse(CloudBackupWorker.canSkipUpload("hash", "hash", "v1", 200, "v2"));
        assertFalse(CloudBackupWorker.canSkipUpload("hash", "hash", "v1", 404, null));
        assertFalse(CloudBackupWorker.canSkipUpload("hash", "hash", "v1", 200, null));
    }

    @Test
    public void cloudPayloadUsesSavedForegroundBytesAndSanitizesLegacyDatabases() throws Exception {
        JSONObject cloud = new JSONObject().put("provider", "webdav")
                .put("remoteEtag", "old").put("remoteContentHash", "old-hash")
                .put("lastUploadAt", "2026-01-01T00:00:00Z");
        JSONObject root = new JSONObject()
                .put("assets", new JSONArray().put(new JSONObject().put("name", "Camera")))
                .put("reminders", new JSONArray().put(new JSONObject().put("title", "local")))
                .put("settings", new JSONObject().put("cloudSync", cloud));
        String foreground = "{\n  \"assets\": [{\"name\": \"Camera\"}]\n}";

        assertEquals(foreground, CloudBackupWorker.cloudPayload(root, foreground));
        JSONObject legacyBackup = new JSONObject(CloudBackupWorker.cloudPayload(root, ""));
        assertFalse(legacyBackup.has("reminders"));
        JSONObject backupCloud = legacyBackup.getJSONObject("settings").getJSONObject("cloudSync");
        assertFalse(backupCloud.has("remoteEtag"));
        assertFalse(backupCloud.has("remoteContentHash"));
        assertFalse(backupCloud.has("lastUploadAt"));
        assertEquals("webdav", backupCloud.getString("provider"));
        assertTrue(root.has("reminders"));
        assertEquals("old", cloud.getString("remoteEtag"));
    }
}
