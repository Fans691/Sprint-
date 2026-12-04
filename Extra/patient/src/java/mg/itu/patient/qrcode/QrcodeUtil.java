package mg.itu.patient.qrcode;

import java.awt.image.BufferedImage;
import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;
import javax.imageio.ImageIO;
import java.net.URISyntaxException;
import java.net.URL;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;

public class QrcodeUtil {
    private static final String PYTHON_PROPERTY = "patient.qrcode.python";
    private static final Path QR_CODE_DIRECTORY = Paths.get("/usr/local/CDN/patient");

    public final String id;
    public final File file;

    public QrcodeUtil(String id) {
        validateId(id);
        this.id = id;
        this.file = getQRCODE(id);
    }

    public File getQRCODE(String id) {
        validateId(id);
        return QR_CODE_DIRECTORY.resolve(id).resolve("qrcode").resolve("patient" + id + ".png").toFile();
    }

    public boolean hasQRCODE() throws IOException {
        return hasQRCODE(id);
    }

    public boolean hasQRCODE(String patientId) throws IOException {
        File qrCode = getQRCODE(patientId);
        if (!qrCode.isFile()) {
            return false;
        }
        BufferedImage image = ImageIO.read(qrCode);
        if (image == null || image.getWidth() < 21 || image.getHeight() < 21
                || (image.getRGB(0, 0) & 0x00FFFFFF) != 0x00FFFFFF) {
            return false;
        }
        for (int y = 0; y < image.getHeight(); y++) {
            for (int x = 0; x < image.getWidth(); x++) {
                if ((image.getRGB(x, y) & 0x00FFFFFF) == 0) {
                    return true;
                }
            }
        }
        return false;
    }

    public File generateQRCODE(String id) throws IOException, InterruptedException {
        validateId(id);
        File qrCode = getQRCODE(id);

        Path script = scriptPath();
        ProcessBuilder processBuilder = new ProcessBuilder(
                pythonExecutable(script).toString(), script.toString(), id);
        processBuilder.redirectErrorStream(true);
        Process process = processBuilder.start();

        StringBuilder output = new StringBuilder();
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
            String line;
            while ((line = reader.readLine()) != null) {
                if (output.length() > 0) {
                    output.append(System.lineSeparator());
                }
                output.append(line);
            }
        }

        int exitCode = process.waitFor();
        if (exitCode != 0 || !hasQRCODE(id)) {
            throw new IOException("La génération du QR code a échoué"
                    + (output.length() == 0 ? "." : " : " + output));
        }
        return qrCode;
    }

    private static Path scriptPath() throws IOException {
        URL resource = QrcodeUtil.class.getResource("server.py");
        if (resource != null && "file".equals(resource.getProtocol())) {
            try {
                return Paths.get(resource.toURI());
            } catch (URISyntaxException exception) {
                throw new IOException("Chemin du générateur QR invalide.", exception);
            }
        }

        Path workingDirectory = Paths.get(System.getProperty("user.dir"));
        Path[] candidates = {
            workingDirectory.resolve("autonome/server.py"),
            workingDirectory.resolve("Extra/patient/autonome/server.py"),
            workingDirectory.resolve("Extra/patient/src/java/mg/itu/patient/qrcode/server.py")
        };
        for (Path candidate : candidates) {
            if (Files.isRegularFile(candidate)) {
                return candidate;
            }
        }
        throw new IOException("Le script de génération QR est introuvable.");
    }

    private static Path pythonExecutable(Path script) {
        String configuredPython = System.getProperty(PYTHON_PROPERTY);
        if (configuredPython != null && !configuredPython.trim().isEmpty()) {
            return Paths.get(configuredPython);
        }

        Path workingDirectory = Paths.get(System.getProperty("user.dir"));
        Path[] workingDirectoryCandidates = {
            workingDirectory.resolve("autonome/venv/bin/python"),
            workingDirectory.resolve("autonome/venv/bin/python3"),
            workingDirectory.resolve("autonome/venv/Scripts/python.exe"),
            workingDirectory.resolve("Extra/patient/autonome/venv/bin/python"),
            workingDirectory.resolve("Extra/patient/autonome/venv/bin/python3"),
            workingDirectory.resolve("Extra/patient/autonome/venv/Scripts/python.exe")
        };
        for (Path candidate : workingDirectoryCandidates) {
            if (Files.isExecutable(candidate)) {
                return candidate;
            }
        }
        for (Path directory = script.getParent(); directory != null; directory = directory.getParent()) {
            Path[] scriptDirectoryCandidates = {
                directory.resolve("autonome/venv/bin/python"),
                directory.resolve("autonome/venv/bin/python3"),
                directory.resolve("autonome/venv/Scripts/python.exe")
            };
            for (Path candidate : scriptDirectoryCandidates) {
                if (Files.isExecutable(candidate)) {
                    return candidate;
                }
            }
        }
        return Paths.get("python3");
    }

    private static void validateId(String id) {
        if (id == null || !id.matches("[0-9]+")) {
            throw new IllegalArgumentException("L’identifiant du patient doit être numérique.");
        }
        try {
            if (Integer.parseInt(id) <= 0) {
                throw new IllegalArgumentException("L’identifiant du patient doit être positif.");
            }
        } catch (NumberFormatException exception) {
            throw new IllegalArgumentException("L’identifiant du patient doit être numérique.", exception);
        }
    }
}