package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import java.util.Arrays;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.TimeZone;
import java.util.concurrent.atomic.AtomicInteger;
import java.time.OffsetDateTime;
import org.json.JSONObject;
import org.junit.Test;

public class ReminderSchedulerTest {
    @Test
    public void stagingAnotherResetPreservesEarlierRecoverableCleanup() {
        String first = "reset_first";
        String second = "reset_second";
        assertEquals("provisional:" + second,
                ReminderScheduler.journalForNewReset("", null, second));
        assertEquals("committed:" + first,
                ReminderScheduler.journalForNewReset("committed:" + first, null, second));
        assertEquals("committed:" + first,
                ReminderScheduler.journalForNewReset("provisional:" + first, first, second));
        assertEquals("provisional:" + second,
                ReminderScheduler.journalForNewReset("provisional:" + first, null, second));
        assertEquals("provisional:" + second,
                ReminderScheduler.journalForNewReset("committed:invalid", null, second));
    }

    @Test
    public void committedResetJournalSurvivesLaterDataSavesButAbortedStageDoesNotClear() {
        String id = "reset_123_456";
        assertEquals(id, ReminderScheduler.recoverableResetId("committed:" + id, null));
        assertEquals(id, ReminderScheduler.recoverableResetId("provisional:" + id, id));
        assertNull(ReminderScheduler.recoverableResetId("provisional:" + id, null));
        assertNull(ReminderScheduler.recoverableResetId("provisional:" + id, "reset_other"));
        assertNull(ReminderScheduler.recoverableResetId("committed:bad-id", null));
    }

    @Test
    public void resetCleanupFailuresArmRetryUntilCleanupSucceeds() {
        AtomicInteger attempts = new AtomicInteger();
        AtomicInteger alarms = new AtomicInteger();
        assertFalse(ReminderScheduler.cleanupWithRetry(() -> {
            attempts.incrementAndGet();
            return false;
        }, alarms::incrementAndGet));
        assertFalse(ReminderScheduler.cleanupWithRetry(() -> {
            attempts.incrementAndGet();
            throw new IllegalStateException("temporarily unavailable");
        }, alarms::incrementAndGet));
        assertTrue(ReminderScheduler.cleanupWithRetry(() -> {
            attempts.incrementAndGet();
            return true;
        }, alarms::incrementAndGet));
        assertEquals(3, attempts.get());
        assertEquals(2, alarms.get());
        assertFalse(ReminderScheduler.cleanupWithRetry(() -> false,
                () -> { throw new IllegalStateException("alarm unavailable"); }));
    }

    @Test
    public void legacyTimestampsPreserveFractionalSecondsAndMinuteOffsets() throws Exception {
        for (String value : Arrays.asList("2027-01-01T09:00:00.123456Z",
                "2027-01-01T09:00:00.1Z", "2027-01-01T09:00:00+05:30",
                "2027-01-01T09:00:00.654321+05:45", "2027-01-01T09:00:00-03:30")) {
            JSONObject reminder = new JSONObject().put("id", "legacy")
                    .put("triggerAt", value).put("enabled", true);
            JSONObject payload = new JSONObject()
                    .put("settings", new JSONObject().put("reminderEnabled", true))
                    .put("reminders", new org.json.JSONArray().put(reminder));
            List<ReminderScheduler.ReminderSpec> specs =
                    ReminderScheduler.buildSpecs(payload.toString(), 0L);
            assertEquals("missing reminder for " + value, 1, specs.size());
            assertEquals("wrong timestamp for " + value,
                    OffsetDateTime.parse(value).toInstant().toEpochMilli(),
                    specs.get(0).triggerAtMillis);
        }
    }

    @Test
    public void legacyLocalTimeUsesDeviceZoneAndRejectsTrailingText() throws Exception {
        TimeZone previous = TimeZone.getDefault();
        try {
            TimeZone.setDefault(TimeZone.getTimeZone("Asia/Kathmandu"));
            JSONObject reminder = new JSONObject().put("id", "legacy")
                    .put("triggerAt", "2027-01-01T09:00:00.125").put("enabled", true);
            JSONObject payload = new JSONObject()
                    .put("settings", new JSONObject().put("reminderEnabled", true))
                    .put("reminders", new org.json.JSONArray().put(reminder));
            List<ReminderScheduler.ReminderSpec> specs =
                    ReminderScheduler.buildSpecs(payload.toString(), 0L);
            assertEquals(1, specs.size());
            assertEquals(OffsetDateTime.parse("2027-01-01T09:00:00.125+05:45")
                    .toInstant().toEpochMilli(), specs.get(0).triggerAtMillis);
            reminder.put("triggerAt", "2027-01-01T09:00:00.125Zinvalid");
            assertTrue(ReminderScheduler.buildSpecs(payload.toString(), 0L).isEmpty());
        } finally {
            TimeZone.setDefault(previous);
        }
    }

    @Test
    public void onlyExplicitCompleteResetClearsBatchHistory() throws Exception {
        JSONObject reset = new JSONObject("{\"_clearReminderBatches\":true,"
                + "\"settings\":{\"reminderEnabled\":false},"
                + "\"categories\":[],\"tags\":[],\"assets\":[],\"wishes\":[],"
                + "\"recoveryRecords\":[],\"reminders\":[],\"snapshots\":[]}");
        assertTrue(ReminderScheduler.shouldClearReminderBatches(reset));
        JSONObject missingMarker = new JSONObject(reset.toString());
        missingMarker.remove("_clearReminderBatches");
        assertFalse(ReminderScheduler.shouldClearReminderBatches(missingMarker));
        JSONObject missingCollection = new JSONObject(reset.toString());
        missingCollection.remove("assets");
        assertFalse(ReminderScheduler.shouldClearReminderBatches(missingCollection));
        JSONObject retainedData = new JSONObject(reset.toString());
        retainedData.getJSONArray("assets").put(new JSONObject());
        assertFalse(ReminderScheduler.shouldClearReminderBatches(retainedData));
        JSONObject enabled = new JSONObject(reset.toString());
        enabled.getJSONObject("settings").put("reminderEnabled", true);
        assertFalse(ReminderScheduler.shouldClearReminderBatches(enabled));
        JSONObject current = new JSONObject(reset.toString());
        current.put("_clearReminderBatches", "reset_123_456");
        assertTrue(ReminderScheduler.shouldClearReminderBatches(current));
        current.put("_clearReminderBatches", "unrelated");
        assertFalse(ReminderScheduler.shouldClearReminderBatches(current));
    }

    @Test
    public void buildsIndependentFutureReminderIdentities() {
        List<ReminderScheduler.ReminderSpec> specs = ReminderScheduler.buildSpecs(
                true,
                Arrays.asList(
                        new ReminderScheduler.ReminderInput(
                                "asset:a:expiry", "a", "expiry", 4102531200000L,
                                "Valora", "A", true),
                        new ReminderScheduler.ReminderInput(
                                "asset:b:expiry", "b", "expiry", 4102531200000L,
                                "Valora", "B", true)),
                0L);

        assertEquals(2, specs.size());
        assertNotEquals(specs.get(0).notificationId, specs.get(1).notificationId);
        assertNotEquals(specs.get(0).id, specs.get(1).id);
        assertEquals(specs.get(0).notificationId,
                ReminderScheduler.notificationIdFor(specs.get(0).id));
    }

    @Test
    public void ignoresDisabledPastAndDuplicateRecords() {
        List<ReminderScheduler.ReminderSpec> specs = ReminderScheduler.buildSpecs(
                true,
                Arrays.asList(
                        new ReminderScheduler.ReminderInput(
                                "future", "", "expiry", 4102531200000L,
                                "Valora", "", true),
                        new ReminderScheduler.ReminderInput(
                                "future", "", "expiry", 4102531200000L,
                                "Valora", "", true),
                        new ReminderScheduler.ReminderInput(
                                "past", "", "expiry", 1000L,
                                "Valora", "", true),
                        new ReminderScheduler.ReminderInput(
                                "disabled", "", "expiry", 4102531200000L,
                                "Valora", "", false)),
                1700000000000L);

        assertEquals(1, specs.size());
        assertEquals("future", specs.get(0).id);
    }

    @Test
    public void disabledGlobalSettingProducesNoSchedules() {
        assertTrue(ReminderScheduler.buildSpecs(
                false,
                Arrays.asList(new ReminderScheduler.ReminderInput(
                        "future", "", "expiry", 4102531200000L,
                        "Valora", "", true)),
                0L).isEmpty());
    }

    @Test
    public void notificationIdentityIsStableForAlarmRestoration() {
        ReminderScheduler.ReminderSpec original = new ReminderScheduler.ReminderSpec(
                "asset:stable:expiry", "stable", "expiry", 4102444800000L,
                "Valora", "Review stable");

        assertEquals(original.notificationId,
                ReminderScheduler.notificationIdFor(original.id));
        assertEquals(original.notificationId,
                ReminderScheduler.notificationIdFor("asset:stable:expiry"));
    }

    @Test
    public void olderOrDisabledRemindersRemainAvailableForLegacyCleanup() throws Exception {
        String payload = "{\"settings\":{\"reminderEnabled\":false},\"reminders\":["
                + "{\"id\":\"asset:old:expiry\",\"enabled\":false},"
                + "{\"id\":\"asset:old:expiry\",\"enabled\":false},"
                + "{\"id\":\"asset:other:expiry\",\"enabled\":false},{}]}";

        List<ReminderScheduler.ReminderSpec> legacy = ReminderScheduler.knownReminderIds(payload);
        assertEquals(2, legacy.size());
        assertEquals("asset:old:expiry", legacy.get(0).id);
        assertEquals("asset:other:expiry", legacy.get(1).id);
        assertTrue(ReminderScheduler.buildSpecs(payload, System.currentTimeMillis()).isEmpty());
    }

    @Test
    public void legacyCleanupWaitsForTheReminderCollectionToBeMigrated() throws Exception {
        assertFalse(ReminderScheduler.hasReminderRecords(""));
        assertFalse(ReminderScheduler.hasReminderRecords("{\"assets\":[]}"));
        assertTrue(ReminderScheduler.hasReminderRecords("{\"reminders\":[]}"));
    }

    @Test
    public void journalRetainsPriorDesiredAndLegacyIdentitiesDespiteHashCollisions() {
        ReminderScheduler.ReminderSpec old = new ReminderScheduler.ReminderSpec(
                "asset:Aa:expiry", "Aa", "expiry", 100L, "", "");
        ReminderScheduler.ReminderSpec next = new ReminderScheduler.ReminderSpec(
                "asset:BB:expiry", "BB", "expiry", 200L, "", "");
        ReminderScheduler.ReminderSpec duplicate = new ReminderScheduler.ReminderSpec(
                "asset:Aa:expiry", "Aa", "expiry", 300L, "", "");
        assertEquals(old.notificationId, next.notificationId);

        List<ReminderScheduler.ReminderSpec> journal = ReminderScheduler.mergeKnownSpecs(
                Collections.singletonList(old), Collections.singletonList(next),
                Collections.singletonList(duplicate));
        assertEquals(2, journal.size());
        assertEquals(old.id, journal.get(0).id);
        assertEquals(next.id, journal.get(1).id);
    }

    @Test
    public void earlierRemindersAreScheduledFirstWhenCapacityIsLimited() {
        List<ReminderScheduler.ReminderSpec> specs = ReminderScheduler.buildSpecs(
                true,
                Arrays.asList(
                        new ReminderScheduler.ReminderInput(
                                "later", "", "expiry", 4000L, "", "", true),
                        new ReminderScheduler.ReminderInput(
                                "earlier", "", "expiry", 2000L, "", "", true)),
                1000L);

        assertEquals("earlier", specs.get(0).id);
        assertEquals("later", specs.get(1).id);
    }

    @Test
    public void queueKeepsEveryReminderWithoutDependingOnAlarmQuota() {
        List<ReminderScheduler.ReminderInput> inputs = new ArrayList<>();
        for (int index = 0; index < 1200; index++) {
            inputs.add(new ReminderScheduler.ReminderInput(
                    "asset:" + index, "" + index, "expiry", 2000L + index,
                    "Valora", "Asset " + index, true));
        }

        List<ReminderScheduler.ReminderSpec> queue = ReminderScheduler.reconcileQueue(
                true, inputs, Collections.emptyList(), 1000L);
        assertEquals(1200, queue.size());
        assertEquals("asset:0", queue.get(0).id);
        assertEquals("asset:1199", queue.get(1199).id);
    }

    @Test
    public void queuedOverdueReminderSurvivesRestartAndTimezoneChange() throws Exception {
        ReminderScheduler.ReminderSpec queued = new ReminderScheduler.ReminderSpec(
                "asset:a:expiry", "a", "expiry", 2000L, "old title", "old body",
                "2026-11-30");
        ReminderScheduler.ReminderSpec roundTrip =
                ReminderScheduler.ReminderSpec.fromJson(queued.toJson());
        assertEquals("2026-11-30", roundTrip.triggerDate);
        ReminderScheduler.ReminderInput updated = new ReminderScheduler.ReminderInput(
                "asset:a:expiry", "a", "expiry", "2026-11-30", 1500L,
                "new title", "new body", false);

        List<ReminderScheduler.ReminderSpec> queue = ReminderScheduler.reconcileQueue(
                true, Collections.singletonList(updated),
                Collections.singletonList(roundTrip), 3000L);
        assertEquals(1, queue.size());
        assertEquals("new body", queue.get(0).body);
        assertEquals(1500L, queue.get(0).triggerAtMillis);
    }

    @Test
    public void queueDoesNotReviveDeletedChangedOrPreviouslyUnqueuedReminders() {
        ReminderScheduler.ReminderSpec old = new ReminderScheduler.ReminderSpec(
                "asset:a:expiry", "a", "expiry", 1000L, "", "", "2026-11-29");
        ReminderScheduler.ReminderInput changed = new ReminderScheduler.ReminderInput(
                old.id, "a", "expiry", "2026-11-28", 900L, "", "", false);
        ReminderScheduler.ReminderInput unqueued = new ReminderScheduler.ReminderInput(
                "asset:b:expiry", "b", "expiry", "2026-11-29", 1000L, "", "", false);

        assertTrue(ReminderScheduler.reconcileQueue(true, Arrays.asList(changed, unqueued),
                Collections.singletonList(old), 2000L).isEmpty());
        assertTrue(ReminderScheduler.reconcileQueue(true, Collections.emptyList(),
                Collections.singletonList(old), 2000L).isEmpty());
        assertTrue(ReminderScheduler.reconcileQueue(false, Collections.singletonList(changed),
                Collections.singletonList(old), 2000L).isEmpty());
    }

    @Test
    public void migrationFreesOnlyTheSlotsNeededForBothQueueAlarms() {
        int[] occupied = {500};
        List<Integer> cancelled = new ArrayList<>();
        Runnable arm = () -> {
            if (occupied[0] >= 500) throw new IllegalStateException("quota");
            occupied[0]++;
        };

        assertTrue(ReminderScheduler.armWithFallback(500, arm, arm, index -> {
            cancelled.add(index);
            occupied[0]--;
        }));
        assertEquals(Arrays.asList(0, 1), cancelled);
        assertEquals(500, occupied[0]);
    }

    @Test
    public void nonQuotaAlarmFailureDoesNotCancelLegacyAlarms() {
        List<Integer> cancelled = new ArrayList<>();
        assertFalse(ReminderScheduler.armWithFallback(500,
                () -> { throw new SecurityException("denied"); },
                () -> {}, cancelled::add));
        assertTrue(cancelled.isEmpty());
    }

    @Test
    public void deliveredReminderIsNotRevivedByClockOrTimezoneMovingBack() {
        ReminderScheduler.ReminderInput sameDay = new ReminderScheduler.ReminderInput(
                "asset:a:expiry", "a", "expiry", "2026-11-29", 3000L,
                "", "", true);
        Map<String, String> delivered = new LinkedHashMap<>();
        delivered.put(sameDay.id, "date:2026-11-29");

        assertTrue(ReminderScheduler.reconcileQueue(true, Collections.singletonList(sameDay),
                Collections.emptyList(), delivered, 2000L).isEmpty());
        ReminderScheduler.ReminderInput newDay = new ReminderScheduler.ReminderInput(
                sameDay.id, "a", "expiry", "2026-11-30", 4000L,
                "", "", true);
        List<ReminderScheduler.ReminderSpec> changed = ReminderScheduler.reconcileQueue(
                true, Collections.singletonList(newDay), Collections.emptyList(), delivered, 2000L);
        assertEquals(1, changed.size());
        assertEquals("2026-11-30", changed.get(0).triggerDate);
    }

    @Test
    public void receiptMigrationPreservesQueuedOverdueButDoesNotReviveOldRecords() {
        ReminderScheduler.ReminderInput pending = new ReminderScheduler.ReminderInput(
                "pending", "", "expiry", "2026-11-29", 1000L, "", "", false);
        ReminderScheduler.ReminderInput old = new ReminderScheduler.ReminderInput(
                "old", "", "expiry", "2026-11-29", 1000L, "", "", false);
        ReminderScheduler.ReminderSpec queued = new ReminderScheduler.ReminderSpec(
                pending.id, "", "expiry", 1000L, "", "", "2026-11-29");

        Map<String, String> receipts = ReminderScheduler.initialPastReceipts(
                Arrays.asList(pending, old), Collections.singletonList(queued), 2000L);
        assertFalse(receipts.containsKey("pending"));
        assertEquals("date:2026-11-29", receipts.get("old"));
    }
}
