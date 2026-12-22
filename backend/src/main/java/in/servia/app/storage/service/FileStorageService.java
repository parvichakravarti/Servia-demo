package in.servia.app.storage.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.NoSuchElementException;
import java.util.Set;
import java.util.UUID;

@Service
public class FileStorageService {

    private static final Set<String> ALLOWED_FOLDERS = Set.of("kyc", "bookings", "reviews", "support", "profiles");
    private final Path rootDir;

    public FileStorageService(@Value("${servia.storage.local-dir:./servia-uploads}") String localDir) throws IOException {
        this.rootDir = Paths.get(localDir).toAbsolutePath().normalize();
        Files.createDirectories(this.rootDir);
    }

    public StoredFile store(String folder, MultipartFile file) throws IOException {
        if (!ALLOWED_FOLDERS.contains(folder)) {
            throw new IllegalArgumentException("Unsupported upload folder: " + folder);
        }
        if (file == null || file.isEmpty()) {
            throw new IllegalArgumentException("Uploaded file must not be empty");
        }
        String original = file.getOriginalFilename() == null ? "file.bin" : Paths.get(file.getOriginalFilename()).getFileName().toString();
        String safeName = original.replaceAll("[^a-zA-Z0-9._-]", "_");
        String storageKey = folder + "/" + UUID.randomUUID() + "_" + safeName;
        Path target = rootDir.resolve(storageKey).normalize();
        if (!target.startsWith(rootDir)) {
            throw new IllegalArgumentException("Invalid file path");
        }
        Files.createDirectories(target.getParent());
        Files.write(target, file.getBytes());
        return new StoredFile(storageKey, original, file.getContentType() == null ? "application/octet-stream" : file.getContentType());
    }

    public StoredFile storeDemoPlaceholder(String folder, String fileName, String content) throws IOException {
        if (!ALLOWED_FOLDERS.contains(folder)) {
            throw new IllegalArgumentException("Unsupported upload folder: " + folder);
        }
        String safeName = fileName.replaceAll("[^a-zA-Z0-9._-]", "_");
        String storageKey = folder + "/" + UUID.randomUUID() + "_" + safeName;
        Path target = rootDir.resolve(storageKey).normalize();
        Files.createDirectories(target.getParent());
        Files.writeString(target, content, StandardCharsets.UTF_8);
        return new StoredFile(storageKey, fileName, "text/plain");
    }

    public Resource load(String storageKey) throws IOException {
        Path file = rootDir.resolve(storageKey).normalize();
        if (!file.startsWith(rootDir) || !Files.exists(file)) {
            throw new NoSuchElementException("Stored document not found");
        }
        return new UrlResource(file.toUri());
    }

    public record StoredFile(String storageKey, String originalFileName, String mimeType) {}
}
