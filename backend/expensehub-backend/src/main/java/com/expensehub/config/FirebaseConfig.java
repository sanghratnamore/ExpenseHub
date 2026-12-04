package com.expensehub.config;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.ResourceLoader;
import org.springframework.stereotype.Component;

import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;

@Component
@RequiredArgsConstructor
@Slf4j
public class FirebaseConfig {

    private final ResourceLoader resourceLoader;

    @Value("${firebase.service-account-path:}")
    private String serviceAccountPath;

    @PostConstruct
    public void initializeFirebase() {
        try {
            if (!FirebaseApp.getApps().isEmpty()) {
                log.info("Firebase Admin SDK already initialized");
                return;
            }

            if (serviceAccountPath == null || serviceAccountPath.isBlank()) {
                log.warn("firebase.service-account-path is empty. Push notifications disabled.");
                return;
            }

            String path = serviceAccountPath.trim();

            if (path.startsWith("file:")) {
                path = path.substring(5);
            }

            File file = new File(path);

            if (file.exists() && file.isFile()) {
                try (InputStream serviceAccount = new FileInputStream(file)) {
                    initialize(serviceAccount);
                }
                return;
            }

            Resource resource = resourceLoader.getResource(serviceAccountPath);

            if (resource.exists()) {
                try (InputStream serviceAccount = resource.getInputStream()) {
                    initialize(serviceAccount);
                }
                return;
            }

            log.warn(
                    "Firebase service account not found at: {}. Push notifications disabled.",
                    file.getAbsolutePath()
            );

        } catch (Exception e) {
            log.warn(
                    "Firebase initialization failed: {}. Push notifications disabled.",
                    e.getMessage()
            );
        }
    }

    private void initialize(InputStream serviceAccount) throws Exception {
        FirebaseOptions options = FirebaseOptions.builder()
                .setCredentials(GoogleCredentials.fromStream(serviceAccount))
                .build();

        FirebaseApp.initializeApp(options);

        log.info("Firebase Admin SDK initialized for project: {}", options.getProjectId());
    }
}