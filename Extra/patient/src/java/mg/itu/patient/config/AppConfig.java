package mg.itu.patient.config;

public final class AppConfig {

    private AppConfig() {}

    // --- Base de donnees ---
    public static final String DB_URL = env("PATIENT_DB_URL", "jdbc:mysql://localhost:3306/patient_db?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC");
    public static final String DB_USER = env("PATIENT_DB_USER", "patient");
    public static final String DB_PASSWORD = env("PATIENT_DB_PASSWORD", "patient");

    // --- RabbitMQ ---
    public static final String RABBITMQ_HOST = env("RABBITMQ_HOST", "localhost");
    public static final int RABBITMQ_PORT = Integer.parseInt(env("RABBITMQ_PORT", "5672"));
    public static final String RABBITMQ_USER = env("RABBITMQ_USER", "guest");
    public static final String RABBITMQ_PASSWORD = env("RABBITMQ_PASSWORD", "guest");
    public static final String RABBITMQ_VHOST = env("RABBITMQ_VHOST", "/");
    public static final String RABBITMQ_EXCHANGE = "hopital.patients";
    public static final String RABBITMQ_QUEUE = "patient.qrcode";
    public static final String RABBITMQ_ROUTING_KEY = "patient.qrcode";

    // --- CDN ---
    public static final String CDN_URL = env("CDN_URL", "http://localhost:7777");
    public static final String CDN_DIR = env("CDN_DIR", "/usr/local/CDN");

    private static String env(String name, String defaultValue) {
        String value = System.getenv(name);
        if (value != null && !value.trim().isEmpty()) {
            return value.trim();
        }
        String prop = System.getProperty(name);
        if (prop != null && !prop.trim().isEmpty()) {
            return prop.trim();
        }
        return defaultValue;
    }
}
