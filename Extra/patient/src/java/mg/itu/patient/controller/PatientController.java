package mg.itu.patient.controller;

import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import mg.itu.framework.annotation.Binding;
import mg.itu.framework.annotation.Controller;
import mg.itu.framework.annotation.UrlMapping;
import mg.itu.framework.annotation.WebApi;
import mg.itu.framework.model.ModelAndView;
import mg.itu.patient.config.AppConfig;
import mg.itu.patient.model.Patient;
import mg.itu.patient.rabbitmq.PatientProducer;
import mg.itu.patient.service.PatientService;

@Controller
public class PatientController {

    private final PatientService service;

    public PatientController() {
        service = new PatientService();
        try {
            PatientProducer producer = new PatientProducer();
            service.setProducer(producer);
            System.out.println("[Patient] Producteur RabbitMQ initialise.");
        } catch (Exception e) {
            System.err.println("[Patient] RabbitMQ indisponible, l'application fonctionne sans messages : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/", method = "GET")
    public ModelAndView home() {
        return list();
    }

    @UrlMapping(url = "/patients", method = "GET")
    public ModelAndView list() {
        try {
            return patientsPage(service.findAll(), null);
        } catch (SQLException e) {
            return errorPage("Erreur lors du chargement des patients : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/patient-search", method = "GET")
    public ModelAndView search(String q) {
        try {
            List<Patient> results = service.search(q);
            ModelAndView mv = patientsPage(results, null);
            mv.addObject("searchQuery", q == null ? "" : q);
            return mv;
        } catch (SQLException e) {
            return errorPage("Erreur lors de la recherche : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/patient-form", method = "GET")
    public ModelAndView form() {
        return patientForm(new Patient(), false, null);
    }

    @UrlMapping(url = "/patient-edit", method = "GET")
    public ModelAndView edit(int id) {
        try {
            Patient patient = service.findById(id);
            if (patient == null) {
                return patientsPage(service.findAll(), "Ce patient n'existe pas.");
            }
            return patientForm(patient, true, null);
        } catch (SQLException e) {
            return errorPage("Erreur : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/patient-fiche", method = "GET")
    public ModelAndView detail(int id) {
        try {
            Patient patient = service.findById(id);
            if (patient == null) {
                return patientsPage(service.findAll(), "Ce patient n'existe pas.");
            }
            ModelAndView mv = new ModelAndView("patient-detail");
            mv.addObject("patient", patient);
            mv.addObject("cdnUrl", AppConfig.CDN_URL);
            return mv;
        } catch (SQLException e) {
            return errorPage("Erreur : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/patient-save", method = "POST")
    public ModelAndView save(@Binding("patient") Patient patient) {
        try {
            String error = service.validate(patient);
            if (error != null) {
                return patientForm(patient, patient.getId() > 0, error);
            }
            boolean creation = patient.getId() <= 0;
            service.save(patient);
            return patientsPage(service.findAll(),
                    creation ? "Le dossier du patient a ete cree."
                             : "Les informations du patient ont ete mises a jour.");
        } catch (SQLException e) {
            return patientForm(patient, patient.getId() > 0, "Erreur d'enregistrement : " + e.getMessage());
        }
    }

    @UrlMapping(url = "/patient-delete", method = "POST")
    public ModelAndView delete(int id) {
        try {
            boolean removed = service.deleteById(id);
            return patientsPage(service.findAll(),
                    removed ? "Le dossier du patient a ete supprime."
                            : "Ce patient n'existe plus.");
        } catch (SQLException e) {
            return errorPage("Erreur lors de la suppression : " + e.getMessage());
        }
    }

    @WebApi
    @UrlMapping(url = "/api/patients", method = "GET")
    public List<Patient> apiList() {
        try {
            return service.findAll();
        } catch (SQLException e) {
            return new ArrayList<>();
        }
    }

    private ModelAndView patientsPage(List<Patient> patients, String message) {
        ModelAndView mv = new ModelAndView("patients");
        mv.addObject("patients", patients);
        mv.addObject("message", message);
        mv.addObject("cdnUrl", AppConfig.CDN_URL);
        return mv;
    }

    private ModelAndView patientForm(Patient patient, boolean editing, String error) {
        ModelAndView mv = new ModelAndView("patient-form");
        mv.addObject("patient", patient);
        mv.addObject("editing", editing);
        mv.addObject("error", error);
        return mv;
    }

    private ModelAndView errorPage(String message) {
        ModelAndView mv = new ModelAndView("patients");
        mv.addObject("patients", new ArrayList<>());
        mv.addObject("message", message);
        mv.addObject("cdnUrl", AppConfig.CDN_URL);
        return mv;
    }
}
