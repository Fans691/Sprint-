package mg.itu.patient.service;

import java.sql.SQLException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.List;

import mg.itu.patient.dao.PatientDao;
import mg.itu.patient.model.Patient;
import mg.itu.patient.rabbitmq.PatientProducer;

public class PatientService {

    private final PatientDao dao = new PatientDao();
    private PatientProducer producer;

    public void setProducer(PatientProducer producer) {
        this.producer = producer;
    }

    public List<Patient> findAll() throws SQLException {
        return dao.findAll();
    }

    public List<Patient> search(String query) throws SQLException {
        if (query == null || query.trim().isEmpty()) {
            return findAll();
        }
        return dao.search(query.trim());
    }

    public Patient findById(int id) throws SQLException {
        return dao.findById(id);
    }

    public String validate(Patient patient) throws SQLException {
        if (patient.getNom() == null || patient.getNom().trim().isEmpty()
                || patient.getPrenom() == null || patient.getPrenom().trim().isEmpty()) {
            return "Le nom et le prenom sont obligatoires.";
        }
        if (patient.getDateNaissance() == null || patient.getDateNaissance().trim().isEmpty()) {
            return "La date de naissance est obligatoire.";
        }
        try {
            LocalDate birthDate = LocalDate.parse(patient.getDateNaissance().trim());
            if (birthDate.isAfter(LocalDate.now())) {
                return "La date de naissance ne peut pas etre dans le futur.";
            }
        } catch (DateTimeParseException e) {
            return "La date de naissance n'est pas valide (format attendu : AAAA-MM-JJ).";
        }
        String sexe = patient.getSexe() == null ? "" : patient.getSexe().trim();
        if (!"M".equals(sexe) && !"F".equals(sexe)) {
            return "Le sexe doit etre M ou F.";
        }
        String email = patient.getEmail() == null ? "" : patient.getEmail().trim();
        if (!email.isEmpty()) {
            Patient existing = dao.findByEmail(email);
            if (existing != null && existing.getId() != patient.getId()) {
                return "Un patient avec cet email existe deja.";
            }
        }
        return null;
    }

    public Patient save(Patient patient) throws SQLException {
        normalize(patient);
        boolean creation = patient.getId() <= 0;
        if (creation) {
            int id = dao.insert(patient);
            patient.setId(id);
            publish(PatientProducer.ACTION_CREE, patient);
        } else {
            dao.update(patient);
            publish(PatientProducer.ACTION_MODIFIE, patient);
        }
        return patient;
    }

    public boolean deleteById(int id) throws SQLException {
        boolean deleted = dao.deleteById(id);
        if (deleted) {
            Patient stub = new Patient();
            stub.setId(id);
            publish(PatientProducer.ACTION_SUPPRIME, stub);
        }
        return deleted;
    }

    private void publish(String action, Patient patient) {
        if (producer != null) {
            producer.publier(action, patient.getId(), patient);
        }
    }

    private void normalize(Patient p) {
        p.setNom(trim(p.getNom()));
        p.setPrenom(trim(p.getPrenom()));
        p.setDateNaissance(trim(p.getDateNaissance()));
        p.setSexe(trim(p.getSexe()));
        p.setEmail(trim(p.getEmail()));
        p.setAdresse(trim(p.getAdresse()));
        p.setTelephone(trim(p.getTelephone()));
    }

    private String trim(String v) {
        return v == null ? "" : v.trim();
    }
}
