package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertThrows;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import org.json.JSONException;
import org.junit.Test;

import java.util.ArrayList;
import java.util.List;

public class ReminderBatchStoreTest {
    @Test
    public void resetIncludesDamagedSnapshotKeysButNotCleanupMetadata() {
        assertTrue(ReminderBatchStore.isSnapshotKeyForReset("batch_invalid"));
        assertTrue(ReminderBatchStore.isSnapshotKeyForReset("batch_"));
        assertFalse(ReminderBatchStore.isSnapshotKeyForReset("pending_reset_cleanup"));
        assertFalse(ReminderBatchStore.isSnapshotKeyForReset(null));
    }

    @Test
    public void snapshotRoundTripsEveryReminderAndItsOriginalText() throws Exception {
        List<ReminderScheduler.ReminderSpec> original = new ArrayList<>();
        for (int index = 0; index < 520; index++) {
            original.add(new ReminderScheduler.ReminderSpec(
                    "asset:" + index, "source:" + index, "expiry", 4102531200000L,
                    "提醒", "物品 " + index + "\n到期", "2100-01-01"));
        }

        String snapshot = ReminderBatchStore.encode(original, 1234L);
        original.clear();
        List<ReminderScheduler.ReminderSpec> restored = ReminderBatchStore.decode(snapshot);
        assertEquals(520, restored.size());
        assertEquals("asset:519", restored.get(519).id);
        assertEquals("source:519", restored.get(519).sourceId);
        assertEquals("物品 519\n到期", restored.get(519).body);
        assertEquals("2100-01-01", restored.get(519).triggerDate);
    }

    @Test
    public void keysDistinguishDatesAndCollidingNotificationHashes() {
        ReminderScheduler.ReminderSpec first = new ReminderScheduler.ReminderSpec(
                "asset:Aa:expiry", "Aa", "expiry", 1000L, "", "", "2026-11-29");
        ReminderScheduler.ReminderSpec collision = new ReminderScheduler.ReminderSpec(
                "asset:BB:expiry", "BB", "expiry", 1000L, "", "", "2026-11-29");
        ReminderScheduler.ReminderSpec later = new ReminderScheduler.ReminderSpec(
                first.id, "Aa", "expiry", 2000L, "", "", "2026-11-30");
        assertEquals(first.notificationId, collision.notificationId);
        assertEquals(ReminderBatchStore.keyFor(first), ReminderBatchStore.keyFor(first));
        assertNotEquals(ReminderBatchStore.keyFor(first), ReminderBatchStore.keyFor(collision));
        assertNotEquals(ReminderBatchStore.keyFor(first), ReminderBatchStore.keyFor(later));
    }

    @Test
    public void corruptBatchIsRejectedInsteadOfSilentlyOmittingItems() {
        assertThrows(JSONException.class,
                () -> ReminderBatchStore.decode("{\"items\":[{\"id\":\"a\"}]}"));
        assertThrows(JSONException.class,
                () -> ReminderBatchStore.decode("{\"items\":[null]}"));
        assertThrows(JSONException.class,
                () -> ReminderBatchStore.decode("{\"items\":[]}"));
    }
}
