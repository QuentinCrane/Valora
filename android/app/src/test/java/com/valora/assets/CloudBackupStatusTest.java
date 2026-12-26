package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;

import org.json.JSONObject;
import org.junit.Test;

public class CloudBackupStatusTest {
    @Test
    public void lateWorkerCannotReplaceANewerOutcome() throws Exception {
        String first = CloudBackupStatus.beginRecord(null, "first");
        String failed = CloudBackupStatus.finishRecord(first, "first", "conflict");
        assertEquals("conflict", new JSONObject(failed).getString("state"));

        String second = CloudBackupStatus.beginRecord(failed, "second");
        assertEquals("conflict", new JSONObject(second).getString("state"));
        assertNull(CloudBackupStatus.finishRecord(second, "first", "failed"));
        assertEquals("", CloudBackupStatus.finishRecord(second, "second", ""));
        assertNull(CloudBackupStatus.finishRecord(null, "second", "conflict"));
    }
}
