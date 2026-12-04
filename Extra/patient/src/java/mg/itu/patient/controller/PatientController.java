package mg.itu.patient.controller;

import java.io.IOException;
import java.nio.file.Files;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;

import mg.itu.framework.annotation.Binding;
import mg.itu.framework.annotation.Controller;
import mg.itu.framework.annotation.UrlMapping;
import mg.itu.framework.annotation.WebApi;
import mg.itu.framework.model.ModelAndView;
import mg.itu.patient.model.Patient;
import mg.itu.patient.qrcode.QrcodeUtil;

@Controller
public class PatientController {

    private static final List<Patient> patients = new ArrayList<>();
    private static int sequence = 0;

    static {
        patients.add(new Patient(++sequence, "Rakoto", "Jean", "1985-03-15", "M", "Antananarivo", "034 00 000 01"));
        patients.add(new Patient(++sequence, "Rasoa", "Marie", "1990-07-22", "F", "Antsirabe", "033 00 000 02"));
        patients.add(new Patient(++sequence, "Rabe", "Paul", "1978-11-08", "M", "Fianarantsoa", "032 00 000 03"));
    }

    @UrlMapping(url = "/", method = "GET")
    public synchronized ModelAndView home() {
        return patientsPageWithQRCodes();
    }

    @UrlMapping(url = "/patients", method = "GET")
    public synchronized ModelAndView list() {
        return patientsPageWithQRCodes();
    }

    @UrlMapping(url = "/form", method = "GET")
    public ModelAndView form() {
        return patientForm(new Patient(), false, null);
    }

    @UrlMapping(url = "/edit", method = "GET")
    public synchronized ModelAndView edit(int id) {
        Patient patient = findPatient(id);
        if (patient == null) {
            return patientsPage("Ce patient n’existe pas.");
        }
        return patientForm(patient, true, null);
    }

    @UrlMapping(url = "/detail", method = "GET")
    public synchronized ModelAndView detail(int id) {
        Patient patient = findPatient(id);
        if (patient == null) {
            return patientsPage("Ce patient n’existe pas.");
        }
        ModelAndView mv = new ModelAndView("patient-detail");
        mv.addObject("patient", patient);
        try {
            ensurePatientQRCodes();
            QrcodeUtil qrCodeUtil = new QrcodeUtil(String.valueOf(patient.getId()));
            mv.addObject("qrCode", Base64.getEncoder().encodeToString(Files.readAllBytes(qrCodeUtil.file.toPath())));
            mv.addObject("qrCodeError", null);
        } catch (IOException exception) {
            mv.addObject("qrCode", null);
            mv.addObject("qrCodeError", "Le QR code de ce dossier n’est pas disponible : " + exception.getMessage());
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            mv.addObject("qrCode", null);
            mv.addObject("qrCodeError", "La génération du QR code a été interrompue.");
        }
        return mv;
    }

    @UrlMapping(url = "/save", method = "POST")
    public synchronized ModelAndView save(@Binding("patient") Patient patient) {
        normalize(patient);
        String validationError = validate(patient);
        if (validationError != null) {
            return patientForm(patient, patient.getId() > 0, validationError);
        }

        if (patient.getId() > 0) {
            int index = findPatientIndex(patient.getId());
            if (index < 0) {
                return patientsPage("Ce patient n’existe plus. La liste a été actualisée.");
            }
            patients.set(index, patient);
        } else {
            patient.setId(++sequence);
            try {
                ensurePatientQRCodes(patient);
            } catch (IOException exception) {
                patient.setId(0);
                sequence--;
                return patientForm(patient, false,
                        "Le dossier n’a pas été créé car son QR code n’a pas pu être généré : " + exception.getMessage());
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                patient.setId(0);
                sequence--;
                return patientForm(patient, false,
                        "Le dossier n’a pas été créé car la génération du QR code a été interrompue.");
            }
            patients.add(patient);
        }

        return patientsPage("Les informations du patient ont été enregistrées.");
    }

    @UrlMapping(url = "/delete", method = "POST")
    public synchronized ModelAndView delete(int id) {
        boolean removed = patients.removeIf(patient -> patient.getId() == id);
        return patientsPage(removed
                ? "Le dossier du patient a été supprimé."
                : "Ce patient n’existe plus. La liste a été actualisée.");
    }

    @WebApi
    @UrlMapping(url = "/api/patients", method = "GET")
    public synchronized List<Patient> apiList() {
        return new ArrayList<>(patients);
    }

    private void ensurePatientQRCodes(Patient... additionalPatients) throws IOException, InterruptedException {
        for (Patient existingPatient : patients) {
            ensurePatientQRCode(existingPatient);
        }
        for (Patient additionalPatient : additionalPatients) {
            ensurePatientQRCode(additionalPatient);
        }
    }

    private void ensurePatientQRCode(Patient patient) throws IOException, InterruptedException {
        QrcodeUtil qrCodeUtil = new QrcodeUtil(String.valueOf(patient.getId()));
        if (!qrCodeUtil.hasQRCODE()) {
            qrCodeUtil.generateQRCODE(qrCodeUtil.id);
        }
    }

    private ModelAndView patientsPageWithQRCodes() {
        try {
            ensurePatientQRCodes();
            return patientsPage(null);
        } catch (IOException exception) {
            return patientsPage("Impossible de générer les QR codes des patients : " + exception.getMessage());
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return patientsPage("La génération des QR codes des patients a été interrompue.");
        }
    }

    private ModelAndView patientsPage(String message) {
        ModelAndView mv = new ModelAndView("patients");
        mv.addObject("patients", new ArrayList<>(patients));
        mv.addObject("message", message);
        return mv;
    }

    private ModelAndView patientForm(Patient patient, boolean editing, String error) {
        ModelAndView mv = new ModelAndView("patient-form");
        mv.addObject("patient", patient);
        mv.addObject("editing", editing);
        mv.addObject("error", error);
        return mv;
    }

    private Patient findPatient(int id) {
        int index = findPatientIndex(id);
        return index < 0 ? null : patients.get(index);
    }

    private int findPatientIndex(int id) {
        for (int i = 0; i < patients.size(); i++) {
            if (patients.get(i).getId() == id) {
                return i;
            }
        }
        return -1;
    }

    private void normalize(Patient patient) {
        patient.setNom(trim(patient.getNom()));
        patient.setPrenom(trim(patient.getPrenom()));
        patient.setDateNaissance(trim(patient.getDateNaissance()));
        patient.setGenre(trim(patient.getGenre()));
        patient.setAdresse(trim(patient.getAdresse()));
        patient.setTelephone(trim(patient.getTelephone()));
    }

    private String trim(String value) {
        return value == null ? "" : value.trim();
    }

    private String validate(Patient patient) {
        if (patient.getNom().isEmpty() || patient.getPrenom().isEmpty()
                || patient.getDateNaissance().isEmpty() || patient.getGenre().isEmpty()) {
            return "Renseignez le nom, le prénom, la date de naissance et le genre.";
        }
        if (!"M".equals(patient.getGenre()) && !"F".equals(patient.getGenre())) {
            return "Choisissez un genre proposé dans la liste.";
        }
        try {
            LocalDate birthDate = LocalDate.parse(patient.getDateNaissance());
            if (birthDate.isAfter(LocalDate.now())) {
                return "La date de naissance ne peut pas être dans le futur.";
            }
        } catch (java.time.format.DateTimeParseException exception) {
            return "La date de naissance n’est pas valide.";
        }
        return null;
    }
}
