package com.valora.assets;

import java.io.IOException;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;

import okhttp3.Credentials;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;

/** Creates missing WebDAV collections without following credential-bearing redirects. */
final class WebDavCollections {
    private static final OkHttpClient CLIENT = new OkHttpClient.Builder()
            .connectTimeout(16, TimeUnit.SECONDS)
            .readTimeout(28, TimeUnit.SECONDS)
            .followRedirects(false)
            .followSslRedirects(false)
            .build();

    interface FolderRequest {
        void create(URL url) throws IOException;
    }

    interface UploadRequest<T> {
        T send() throws IOException;
    }

    private WebDavCollections() {}

    static List<URL> parentUrls(String serverUrl, String remotePath) throws Exception {
        // Validate the complete path first, including authority and traversal checks.
        CloudBackupWorker.buildUrl(serverUrl, remotePath);
        List<String> parts = new ArrayList<>();
        for (String part : remotePath.split("/")) {
            if (!part.isEmpty()) parts.add(part);
        }
        List<URL> result = new ArrayList<>();
        StringBuilder folder = new StringBuilder();
        for (int i = 0; i + 1 < parts.size(); i++) {
            if (folder.length() > 0) folder.append('/');
            folder.append(parts.get(i));
            result.add(CloudBackupWorker.buildUrl(serverUrl, folder + "/"));
        }
        return result;
    }

    static void create(URL url, String username, String password) throws IOException {
        Request.Builder request = new Request.Builder().url(url).method("MKCOL", null)
                .header("User-Agent", "Valora-Assets/1.0 WorkManager");
        if (!username.trim().isEmpty() || !password.isEmpty()) {
            request.header("Authorization", Credentials.basic(
                    username.trim(), password, StandardCharsets.UTF_8));
        }
        try (Response response = CLIENT.newCall(request.build()).execute()) {
            // A server can deny MKCOL for an existing collection while still
            // permitting uploads. Retry PUT and let its response decide.
            if (response.code() >= 500) throw new IOException("WebDAV server error");
        }
    }

    static <T> T retryMissingParents(T initial, int status, boolean headExists,
                                     List<URL> parents, FolderRequest folderRequest,
                                     UploadRequest<T> uploadRequest) throws IOException {
        if (status != 409 || headExists || parents.isEmpty()) return initial;
        for (URL parent : parents) folderRequest.create(parent);
        return uploadRequest.send();
    }
}
