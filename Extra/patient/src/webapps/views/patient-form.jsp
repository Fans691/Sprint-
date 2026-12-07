<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="mg.itu.patient.model.Patient" %>
<%@ page import="mg.itu.patient.view.HtmlUtil" %>
<%
    Patient patient = (Patient) request.getAttribute("patient");
    if (patient == null) {
        patient = new Patient();
    }
    boolean editing = Boolean.TRUE.equals(request.getAttribute("editing"));
    Object error = request.getAttribute("error");
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><%= editing ? "Modifier le dossier" : "Nouveau patient" %> | Cabinet médical</title>
    <%@ include file="styles.jspf" %>
</head>
<body>
    <header class="site-header">
        <div class="header-inner">
            <a class="brand" href="<%= request.getContextPath() %>/">
                <span class="brand-mark" aria-hidden="true">C</span>
                <span><span class="brand-name">Cabinet médical</span><span class="brand-caption">Gestion des dossiers</span></span>
            </a>
            <nav class="main-nav" aria-label="Navigation principale">
                <a href="<%= request.getContextPath() %>/patients">Patients</a>
                <a class="active" href="<%= request.getContextPath() %>/patient-form">Nouveau dossier</a>
            </nav>
        </div>
    </header>

    <main class="page">
        <p class="eyebrow"><a class="action-link" href="<%= request.getContextPath() %>/patients">&larr; Retour à la liste</a></p>
        <div class="page-heading">
            <div>
                <p class="eyebrow">Dossier patient</p>
                <h1><%= editing ? "Modifier les informations" : "Ajouter un patient" %></h1>
                <p class="page-intro">Les champs marqués d'un astérisque sont obligatoires.</p>
            </div>
        </div>

        <section class="panel form-panel">
            <% if (error != null) { %>
                <p class="error-message" role="alert"><%= HtmlUtil.escape(error.toString()) %></p>
            <% } %>
            <form action="<%= request.getContextPath() %>/patient-save" method="post">
                <input type="hidden" name="patient.id" value="<%= patient.getId() %>">
                <div class="form-grid">
                    <div class="field">
                        <label for="prenom">Prénom *</label>
                        <input id="prenom" name="patient.prenom" type="text" maxlength="100" autocomplete="given-name" value="<%= HtmlUtil.escape(patient.getPrenom()) %>" required>
                    </div>
                    <div class="field">
                        <label for="nom">Nom *</label>
                        <input id="nom" name="patient.nom" type="text" maxlength="100" autocomplete="family-name" value="<%= HtmlUtil.escape(patient.getNom()) %>" required>
                    </div>
                    <div class="field">
                        <label for="dateNaissance">Date de naissance *</label>
                        <input id="dateNaissance" name="patient.dateNaissance" type="date" max="<%= java.time.LocalDate.now() %>" value="<%= HtmlUtil.escape(patient.getDateNaissance()) %>" required>
                    </div>
                    <div class="field">
                        <label for="sexe">Sexe *</label>
                        <select id="sexe" name="patient.sexe" required>
                            <option value="">Sélectionner</option>
                            <option value="F" <%= "F".equals(patient.getSexe()) ? "selected" : "" %>>Féminin</option>
                            <option value="M" <%= "M".equals(patient.getSexe()) ? "selected" : "" %>>Masculin</option>
                        </select>
                    </div>
                    <div class="field">
                        <label for="email">Email</label>
                        <input id="email" name="patient.email" type="email" maxlength="255" autocomplete="email" value="<%= HtmlUtil.escape(patient.getEmail()) %>" placeholder="Ex. patient@email.mg">
                    </div>
                    <div class="field">
                        <label for="telephone">Téléphone</label>
                        <input id="telephone" name="patient.telephone" type="tel" maxlength="30" autocomplete="tel" value="<%= HtmlUtil.escape(patient.getTelephone()) %>" placeholder="Ex. 034 00 000 00">
                    </div>
                    <div class="field field-full">
                        <label for="adresse">Adresse / ville</label>
                        <input id="adresse" name="patient.adresse" type="text" maxlength="255" autocomplete="street-address" value="<%= HtmlUtil.escape(patient.getAdresse()) %>" placeholder="Ex. Antananarivo">
                    </div>
                </div>
                <div class="form-actions">
                    <button class="button button-primary" type="submit"><%= editing ? "Enregistrer les modifications" : "Créer le dossier" %></button>
                    <a class="button button-secondary" href="<%= request.getContextPath() %>/patients">Annuler</a>
                </div>
            </form>
        </section>
    </main>
</body>
</html>
