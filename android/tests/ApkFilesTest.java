package org.kairos.launcher;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

public final class ApkFilesTest {
    private static void rejects(File root, String name) throws Exception {
        try { ApkFiles.resolve(root, name); throw new AssertionError("Accepted unsafe entry: " + name); }
        catch (IOException expected) { }
    }
    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("kairos-apks");
        try {
            File good = root.resolve("Reader A.APK").toFile();
            try (FileOutputStream out = new FileOutputStream(good)) { out.write(42); }
            if (!ApkFiles.resolve(root.toFile(), good.getName()).equals(good)) throw new AssertionError("Valid file");
            Files.createFile(root.resolve("empty.apk"));
            Files.createDirectory(root.resolve("folder.apk"));
            Files.createSymbolicLink(root.resolve("alias.apk"), good.toPath());
            Files.createSymbolicLink(root.resolve("outside.apk"), new File("/etc/passwd").toPath());
            for (String name : new String[] {"../Reader A.APK", "/etc/passwd", "..\\escape.apk", "empty.apk", "folder.apk", "alias.apk", "outside.apk", "missing.apk"}) rejects(root.toFile(), name);
            if (ApkFiles.list(root.toFile()).size() != 1) throw new AssertionError("Filtered inbox");
            System.out.println("APK_INBOX_PATH_AND_SYMLINK_GUARDS_PASS");
        } finally {
            for (File file : root.toFile().listFiles()) file.delete();
            root.toFile().delete();
        }
    }
}
