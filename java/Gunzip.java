import java.io.IOException;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.zip.GZIPInputStream;

import static java.nio.file.StandardOpenOption.CREATE_NEW;
import static java.nio.file.StandardOpenOption.WRITE;

public final class Gunzip {
    private static final int CHUNK = 256 * 1024;
    private static final long LIMIT = 8L * 1024 * 1024 * 1024;

    static void extract(Path source, Path target, long limit) throws IOException {
        try (var file = Files.newInputStream(source);
             var gzip = new GZIPInputStream(file, CHUNK)) {
            OutputStream output = Files.newOutputStream(target, CREATE_NEW, WRITE);
            try (output) {
                byte[] buffer = new byte[CHUNK];
                long written = 0;
                int count;
                while ((count = gzip.read(buffer)) != -1) {
                    if (count > limit - written) {
                        throw new IOException("Output exceeds extraction limit");
                    }
                    output.write(buffer, 0, count);
                    written += count;
                }
            } catch (IOException failure) {
                try {
                    Files.deleteIfExists(target);
                } catch (IOException cleanup) {
                    failure.addSuppressed(cleanup);
                }
                throw failure;
            }
        }
    }

    public static void main(String[] args) {
        if (args.length != 2) {
            System.err.println("Usage: java Gunzip GZIP_FILE NEW_OUTPUT_FILE");
            System.exit(2);
        }
        try {
            extract(Path.of(args[0]), Path.of(args[1]), LIMIT);
        } catch (IOException failure) {
            System.err.println("Extraction failed: " + failure.getMessage());
            System.exit(1);
        }
    }
}
