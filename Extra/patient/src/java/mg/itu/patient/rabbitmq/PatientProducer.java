package mg.itu.patient.rabbitmq;

import java.io.IOException;
import java.time.Instant;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeoutException;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.rabbitmq.client.AMQP;
import com.rabbitmq.client.BuiltinExchangeType;
import com.rabbitmq.client.Channel;
import com.rabbitmq.client.Connection;
import com.rabbitmq.client.ConnectionFactory;

import mg.itu.patient.config.AppConfig;
import mg.itu.patient.model.Patient;

public class PatientProducer {

    public static final String ACTION_CREE = "CREE";
    public static final String ACTION_MODIFIE = "MODIFIE";
    public static final String ACTION_SUPPRIME = "SUPPRIME";

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private Connection connection;
    private Channel channel;

    public synchronized boolean publier(String action, int id, Patient patient) {
        try {
            Channel ch = canal();

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("action", action);
            body.put("id", id);
            if (!ACTION_SUPPRIME.equals(action) && patient != null) {
                body.put("nom", patient.getNom());
                body.put("prenom", patient.getPrenom());
                body.put("dateNaissance", patient.getDateNaissance());
                body.put("sexe", patient.getSexe());
                body.put("email", patient.getEmail());
            }
            body.put("envoyeLe", Instant.now().toString());

            byte[] json = MAPPER.writeValueAsBytes(body);

            AMQP.BasicProperties props = new AMQP.BasicProperties.Builder()
                    .contentType("application/json")
                    .contentEncoding("UTF-8")
                    .deliveryMode(2)
                    .messageId(UUID.randomUUID().toString())
                    .type(action)
                    .appId("patient-webapp")
                    .timestamp(new Date())
                    .build();

            ch.basicPublish(AppConfig.RABBITMQ_EXCHANGE, AppConfig.RABBITMQ_ROUTING_KEY, props, json);
            ch.waitForConfirmsOrDie(5000);

            System.out.println("[RabbitMQ] " + action + " patient " + id
                    + " -> " + AppConfig.RABBITMQ_EXCHANGE + "/" + AppConfig.RABBITMQ_ROUTING_KEY);
            return true;

        } catch (Exception e) {
            System.err.println("[RabbitMQ] Message NON envoye pour patient " + id + " : " + e.getMessage());
            fermerConnexion();
            return false;
        }
    }

    private Channel canal() throws IOException, TimeoutException {
        if (channel != null && channel.isOpen()) {
            return channel;
        }

        ConnectionFactory factory = new ConnectionFactory();
        factory.setHost(AppConfig.RABBITMQ_HOST);
        factory.setPort(AppConfig.RABBITMQ_PORT);
        factory.setUsername(AppConfig.RABBITMQ_USER);
        factory.setPassword(AppConfig.RABBITMQ_PASSWORD);
        factory.setVirtualHost(AppConfig.RABBITMQ_VHOST);
        factory.setConnectionTimeout(3000);
        factory.setAutomaticRecoveryEnabled(false);

        connection = factory.newConnection("patient-producteur");
        channel = connection.createChannel();

        channel.exchangeDeclare(AppConfig.RABBITMQ_EXCHANGE, BuiltinExchangeType.DIRECT, true);
        channel.queueDeclare(AppConfig.RABBITMQ_QUEUE, true, false, false, null);
        channel.queueBind(AppConfig.RABBITMQ_QUEUE, AppConfig.RABBITMQ_EXCHANGE, AppConfig.RABBITMQ_ROUTING_KEY);
        channel.confirmSelect();

        return channel;
    }

    public synchronized void fermer() {
        fermerConnexion();
    }

    private void fermerConnexion() {
        try {
            if (channel != null && channel.isOpen()) channel.close();
        } catch (Exception ignored) {}
        try {
            if (connection != null && connection.isOpen()) connection.close();
        } catch (Exception ignored) {}
        channel = null;
        connection = null;
    }
}
