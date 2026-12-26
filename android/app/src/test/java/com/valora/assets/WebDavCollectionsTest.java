package com.valora.assets;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertThrows;

import org.junit.Test;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

public class WebDavCollectionsTest {
    @Test
    public void buildsNestedParentsWithinTheConfiguredServer() throws Exception {
        List<URL> parents = WebDavCollections.parentUrls("https://example.com/dav/",
                "one/two/backup.json");
        assertEquals("https://example.com/dav/one/", parents.get(0).toString());
        assertEquals("https://example.com/dav/one/two/", parents.get(1).toString());
        assertEquals(0, WebDavCollections.parentUrls("https://example.com/dav/",
                "backup.json").size());
        assertThrows(Exception.class, () -> WebDavCollections.parentUrls(
                "https://example.com/dav/", "../escape/backup.json"));
    }

    @Test
    public void createsParentsAndRetriesOnlyAConflictForAMissingTarget() throws Exception {
        List<URL> parents = WebDavCollections.parentUrls("https://example.com/dav/",
                "one/two/backup.json");
        List<URL> created = new ArrayList<>();
        AtomicInteger uploads = new AtomicInteger();
        String result = WebDavCollections.retryMissingParents("conflict", 409, false, parents,
                created::add, () -> {
                    uploads.incrementAndGet();
                    return "uploaded";
                });
        assertEquals("uploaded", result);
        assertEquals(parents, created);
        assertEquals(1, uploads.get());

        assertEquals("existing conflict", WebDavCollections.retryMissingParents(
                "existing conflict", 409, true, parents, created::add, () -> "unexpected"));
        assertEquals("precondition", WebDavCollections.retryMissingParents(
                "precondition", 412, false, parents, created::add, () -> "unexpected"));
        assertEquals("no parents", WebDavCollections.retryMissingParents(
                "no parents", 409, false, Collections.emptyList(), created::add, () -> "unexpected"));
        assertEquals(parents, created);
    }

    @Test
    public void sendsMkcolWithoutFollowingRedirectsOrAlteringPassword() throws Exception {
        AtomicReference<String> method = new AtomicReference<>();
        AtomicReference<String> authorization = new AtomicReference<>();
        AtomicInteger redirected = new AtomicInteger();
        AtomicReference<Throwable> serverError = new AtomicReference<>();
        try (ServerSocket server = new ServerSocket(0, 2, InetAddress.getByName("127.0.0.1"))) {
            server.setSoTimeout(5000);
            Thread worker = new Thread(() -> {
                try (Socket socket = server.accept()) {
                    socket.setSoTimeout(3000);
                    BufferedReader reader = new BufferedReader(new InputStreamReader(
                            socket.getInputStream(), StandardCharsets.US_ASCII));
                    String first = reader.readLine();
                    method.set(first == null ? null : first.split(" ")[0]);
                    String line;
                    while ((line = reader.readLine()) != null && !line.isEmpty()) {
                        if (line.regionMatches(true, 0, "Authorization:", 0, 14)) {
                            authorization.set(line.substring(14).trim());
                        }
                    }
                    socket.getOutputStream().write(("HTTP/1.1 302 Found\r\n"
                            + "Location: /redirected/\r\nContent-Length: 0\r\n"
                            + "Connection: close\r\n\r\n").getBytes(StandardCharsets.US_ASCII));
                    socket.getOutputStream().flush();
                    server.setSoTimeout(1000);
                    try (Socket second = server.accept()) {
                        redirected.incrementAndGet();
                        second.getOutputStream().write(("HTTP/1.1 200 OK\r\n"
                                + "Content-Length: 0\r\nConnection: close\r\n\r\n")
                                .getBytes(StandardCharsets.US_ASCII));
                        second.getOutputStream().flush();
                    } catch (SocketTimeoutException expected) {
                        // The client must not contact the redirected location.
                    }
                } catch (Throwable error) {
                    serverError.set(error);
                }
            });
            worker.start();
            URL url = new URL("http://127.0.0.1:" + server.getLocalPort() + "/folder/");
            WebDavCollections.create(url, "  user  ", " pass word ");
            worker.join(8000);
            if (serverError.get() != null) throw new AssertionError(serverError.get());
            assertEquals("MKCOL", method.get());
            assertEquals("Basic " + Base64.getEncoder().encodeToString(
                    "user: pass word ".getBytes(StandardCharsets.UTF_8)), authorization.get());
            assertEquals(0, redirected.get());
        }
    }
}
