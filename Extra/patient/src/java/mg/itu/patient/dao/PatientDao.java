package mg.itu.patient.dao;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import mg.itu.patient.config.AppConfig;
import mg.itu.patient.model.Patient;

public class PatientDao {

    static {
        try {
            Class.forName("com.mysql.cj.jdbc.Driver");
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("Driver MySQL introuvable.", e);
        }
    }

    private Connection connection() throws SQLException {
        return DriverManager.getConnection(AppConfig.DB_URL, AppConfig.DB_USER, AppConfig.DB_PASSWORD);
    }

    private Patient map(ResultSet rs) throws SQLException {
        Patient p = new Patient();
        p.setId(rs.getInt("id"));
        p.setNom(rs.getString("nom"));
        p.setPrenom(rs.getString("prenom"));
        p.setDateNaissance(rs.getString("date_naissance"));
        p.setSexe(rs.getString("sexe"));
        p.setEmail(rs.getString("email"));
        p.setAdresse(rs.getString("adresse"));
        p.setTelephone(rs.getString("telephone"));
        return p;
    }

    public List<Patient> findAll() throws SQLException {
        List<Patient> list = new ArrayList<>();
        try (Connection conn = connection();
             Statement stmt = conn.createStatement();
             ResultSet rs = stmt.executeQuery("SELECT * FROM patients ORDER BY nom, prenom")) {
            while (rs.next()) {
                list.add(map(rs));
            }
        }
        return list;
    }

    public List<Patient> search(String query) throws SQLException {
        List<Patient> list = new ArrayList<>();
        String sql = "SELECT * FROM patients WHERE nom LIKE ? OR prenom LIKE ? OR email LIKE ? ORDER BY nom, prenom";
        String pattern = "%" + query + "%";
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, pattern);
            ps.setString(2, pattern);
            ps.setString(3, pattern);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(map(rs));
                }
            }
        }
        return list;
    }

    public Patient findById(int id) throws SQLException {
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement("SELECT * FROM patients WHERE id = ?")) {
            ps.setInt(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? map(rs) : null;
            }
        }
    }

    public Patient findByEmail(String email) throws SQLException {
        if (email == null || email.isEmpty()) return null;
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement("SELECT * FROM patients WHERE email = ?")) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? map(rs) : null;
            }
        }
    }

    public int insert(Patient p) throws SQLException {
        String sql = "INSERT INTO patients (nom, prenom, date_naissance, sexe, email, adresse, telephone) VALUES (?, ?, ?, ?, ?, ?, ?)";
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setString(1, p.getNom());
            ps.setString(2, p.getPrenom());
            ps.setString(3, p.getDateNaissance());
            ps.setString(4, p.getSexe());
            ps.setString(5, p.getEmail() == null || p.getEmail().isEmpty() ? null : p.getEmail());
            ps.setString(6, p.getAdresse());
            ps.setString(7, p.getTelephone());
            ps.executeUpdate();
            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (keys.next()) {
                    return keys.getInt(1);
                }
            }
        }
        throw new SQLException("L'insertion n'a pas retourne d'identifiant.");
    }

    public void update(Patient p) throws SQLException {
        String sql = "UPDATE patients SET nom=?, prenom=?, date_naissance=?, sexe=?, email=?, adresse=?, telephone=? WHERE id=?";
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, p.getNom());
            ps.setString(2, p.getPrenom());
            ps.setString(3, p.getDateNaissance());
            ps.setString(4, p.getSexe());
            ps.setString(5, p.getEmail() == null || p.getEmail().isEmpty() ? null : p.getEmail());
            ps.setString(6, p.getAdresse());
            ps.setString(7, p.getTelephone());
            ps.setInt(8, p.getId());
            ps.executeUpdate();
        }
    }

    public boolean deleteById(int id) throws SQLException {
        try (Connection conn = connection();
             PreparedStatement ps = conn.prepareStatement("DELETE FROM patients WHERE id = ?")) {
            ps.setInt(1, id);
            return ps.executeUpdate() > 0;
        }
    }
}
