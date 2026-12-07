<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.util.List" %>
<%@ page import="mg.itu.patient.model.Patient" %>
<%@ page import="mg.itu.patient.view.HtmlUtil" %>
<%
    List<Patient> patients = (List<Patient>) request.getAttribute("patients");
    if (patients == null) {
        patients = java.util.Collections.emptyList();
    }
    int women = 0;
    for (Patient patient : patients) {
        if ("F".equals(patient.getSexe())) {
            women++;
        }
    }
    Object pageMessage = request.getAttribute("message");
    String searchQuery = (String) request.getAttribute("searchQuery");
    if (searchQuery == null) searchQuery = "";
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Patients | Cabinet médical</title>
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
                <a class="active" href="<%= request.getContextPath() %>/patients">Patients</a>
                <a href="<%= request.getContextPath() %>/patient-form">Nouveau dossier</a>
            </nav>
        </div>
    </header>

    <main class="page">
        <div class="page-heading">
            <div>
                <p class="eyebrow">Répertoire</p>
                <h1>Patients</h1>
                <p class="page-intro">Consultez et gérez les dossiers du cabinet.</p>
            </div>
            <a class="button button-primary" href="<%= request.getContextPath() %>/patient-form">+ Ajouter un patient</a>
        </div>

        <% if (pageMessage != null && !pageMessage.toString().isEmpty()) { %>
            <p class="notice" role="status"><%= HtmlUtil.escape(pageMessage.toString()) %></p>
        <% } %>

        <section class="summary-grid" aria-label="Résumé des dossiers">
            <div class="panel summary-card"><span class="summary-label">Dossiers enregistrés</span><strong class="summary-value"><%= patients.size() %></strong></div>
            <div class="panel summary-card"><span class="summary-label">Femmes</span><strong class="summary-value"><%= women %></strong></div>
            <div class="panel summary-card"><span class="summary-label">Hommes</span><strong class="summary-value"><%= patients.size() - women %></strong></div>
        </section>

        <section class="panel" aria-labelledby="list-title">
            <div class="list-toolbar">
                <h2 class="list-title" id="list-title">Tous les patients <span class="patient-id">(<span id="visible-count"><%= patients.size() %></span>)</span></h2>
                <form action="<%= request.getContextPath() %>/patient-search" method="get" style="display:flex;gap:8px;">
                    <label>
                        <span class="patient-id" style="position:absolute;left:-10000px">Rechercher un patient</span>
                        <input class="search" id="patient-search" name="q" type="search" placeholder="Rechercher (nom, prénom, email)…" autocomplete="off" value="<%= HtmlUtil.escape(searchQuery) %>">
                    </label>
                    <button class="button button-secondary" type="submit">Rechercher</button>
                </form>
            </div>
            <% if (patients.isEmpty()) { %>
                <div class="empty-state">
                    <strong>Aucun dossier pour le moment</strong>
                    <span>Ajoutez un patient pour commencer le suivi du cabinet.</span>
                </div>
            <% } else { %>
                <div class="table-wrap">
                    <table>
                        <thead>
                            <tr><th>N° dossier</th><th>Patient</th><th>Date de naissance</th><th>Sexe</th><th>Email</th><th>Téléphone</th><th>Adresse</th><th>Actions</th></tr>
                        </thead>
                        <tbody id="patient-rows">
                            <% for (Patient patient : patients) {
                                String fullName = patient.getPrenom() + " " + patient.getNom();
                            %>
                                <tr>
                                    <td class="patient-id">#<%= patient.getId() %></td>
                                    <td><a class="patient-name" href="<%= request.getContextPath() %>/patient-fiche?id=<%= patient.getId() %>"><%= HtmlUtil.escape(fullName) %></a></td>
                                    <td><%= java.time.LocalDate.parse(patient.getDateNaissance()).format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy")) %></td>
                                    <td><span class="gender"><%= "F".equals(patient.getSexe()) ? "Féminin" : "Masculin" %></span></td>
                                    <td><%= HtmlUtil.escape(patient.getEmail()) %></td>
                                    <td><%= HtmlUtil.escape(patient.getTelephone()) %></td>
                                    <td><%= HtmlUtil.escape(patient.getAdresse()) %></td>
                                    <td>
                                        <div class="row-actions">
                                            <a class="action-link" href="<%= request.getContextPath() %>/patient-fiche?id=<%= patient.getId() %>">Voir</a>
                                            <a class="action-link" href="<%= request.getContextPath() %>/patient-edit?id=<%= patient.getId() %>">Modifier</a>
                                            <form class="delete-form" action="<%= request.getContextPath() %>/patient-delete" method="post" onsubmit="return confirm('Supprimer définitivement ce dossier ?');">
                                                <input type="hidden" name="id" value="<%= patient.getId() %>">
                                                <button class="delete-button" type="submit">Supprimer</button>
                                            </form>
                                        </div>
                                    </td>
                                </tr>
                            <% } %>
                        </tbody>
                    </table>
                </div>
            <% } %>
        </section>
    </main>
</body>
</html>
