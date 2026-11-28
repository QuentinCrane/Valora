package com.valora.assets;

import java.text.Normalizer;
import java.util.GregorianCalendar;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Extracts editable suggestions from the OCR text. Empty means ambiguous. */
final class ReceiptFields {
    private static final String MONEY = "([0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(\\.[0-9]{1,2})?(?![0-9.,/年-])";
    private static final Pattern[] TOTALS = {
        total("实付(?:金额)?|實付(?:金額)?|实收(?:金额)?|實收(?:金額)?|\\bamount paid\\b"),
        total("总计|總計|合计|合計|应付(?:金额)?|應付(?:金額)?|\\bgrand total\\b|\\btotal(?: amount)?\\b|\\bamount due\\b")
    };
    private static final Pattern CURRENCY = Pattern.compile("(?:[¥￥$€£]|\\b(?:CNY|RMB|USD|HKD)\\b)\\s*" + MONEY, Pattern.CASE_INSENSITIVE);
    private static final Pattern DATE = Pattern.compile("(?<![0-9])(20[0-9]{2})\\s*[年./-]\\s*(1[0-2]|0?[1-9])\\s*[月./-]\\s*(3[01]|[12][0-9]|0?[1-9])(?![0-9])");

    private static Pattern total(String labels) {
        return Pattern.compile("(?:" + labels + ")[\\t :：]*(?:\\r?\\n[\\t ]*)?(?:[¥￥$€£]|(?:RMB|CNY|USD|HKD))?[\\t ]*" + MONEY, Pattern.CASE_INSENSITIVE);
    }

    private static String amount(Matcher match) {
        return match.group(1).replace(",", "") + (match.group(2) == null ? "" : match.group(2));
    }

    static String price(String text) {
        String normalized = Normalizer.normalize(text, Normalizer.Form.NFKC);
        for (Pattern label : TOTALS) {
            Matcher match = label.matcher(normalized);
            if (match.find()) return amount(match);
        }
        Matcher money = CURRENCY.matcher(normalized);
        if (!money.find()) return "";
        String single = amount(money);
        return money.find() ? "" : single;
    }

    static String date(String text) {
        Matcher match = DATE.matcher(Normalizer.normalize(text, Normalizer.Form.NFKC));
        while (match.find()) {
            int year = Integer.parseInt(match.group(1));
            int month = Integer.parseInt(match.group(2));
            int day = Integer.parseInt(match.group(3));
            GregorianCalendar date = new GregorianCalendar(year, month - 1, day);
            date.setLenient(false);
            try {
                date.getTime();
                return String.format(Locale.US, "%04d-%02d-%02d", year, month, day);
            } catch (IllegalArgumentException ignored) {
                // Continue to the next date if OCR produced an impossible one.
            }
        }
        return "";
    }

    private ReceiptFields() {}
}
