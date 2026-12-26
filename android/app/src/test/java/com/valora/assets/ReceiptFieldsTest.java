package com.valora.assets;

import org.junit.Test;
import static org.junit.Assert.assertEquals;

public class ReceiptFieldsTest {
    @Test public void ranksPaidTotalAndNormalizesGroupedFullWidthAmounts() {
        assertEquals("1280.40", ReceiptFields.price("合計 1,500.00\n實付金額：\n￥１，２８０．４０\n找零 20"));
        assertEquals("18.00", ReceiptFields.price("Subtotal 16.00\nTotal $18.00\nCash $20.00"));
    }

    @Test public void leavesAmbiguousNumbersBlank() {
        assertEquals("", ReceiptFields.price("2026-12-05\n订单号 9361152"));
        assertEquals("", ReceiptFields.price("Item A $4.40\nItem B $8.80"));
        assertEquals("24.90", ReceiptFields.price("合计\n¥24.90"));
    }

    @Test public void readsWholeDateAndChecksCalendar() {
        assertEquals("2026-12-31", ReceiptFields.date("2026-02-30\n日期 ２０２６年１２月３１日"));
        assertEquals("", ReceiptFields.date("2025/02/29"));
    }
}
