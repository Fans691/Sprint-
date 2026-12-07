CREATE DATABASE IF NOT EXISTS patient_db
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE patient_db;

CREATE TABLE IF NOT EXISTS patients (
    id              INT AUTO_INCREMENT PRIMARY KEY,
    nom             VARCHAR(100)  NOT NULL,
    prenom          VARCHAR(100)  NOT NULL,
    date_naissance  DATE          NOT NULL,
    sexe            CHAR(1)       NOT NULL CHECK (sexe IN ('M', 'F')),
    email           VARCHAR(255)  NULL,
    adresse         VARCHAR(255)  NULL,
    telephone       VARCHAR(30)   NULL,
    UNIQUE KEY uq_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO patients (nom, prenom, date_naissance, sexe, email, adresse, telephone) VALUES
    ('Rakoto', 'Jean',  '1985-03-15', 'M', 'jean.rakoto@email.mg',  'Antananarivo',  '034 00 000 01'),
    ('Rasoa',  'Marie', '1990-07-22', 'F', 'marie.rasoa@email.mg',  'Antsirabe',     '033 00 000 02'),
    ('Rabe',   'Paul',  '1978-11-08', 'M', 'paul.rabe@email.mg',    'Fianarantsoa',  '032 00 000 03');
