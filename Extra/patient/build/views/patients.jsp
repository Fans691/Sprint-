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
        if ("F".equals(patient.getGenre())) {
            women++;
        }
    }
    Object pageMessage = request.getAttribute("message");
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
                <a href="<%= request.getContextPath() %>/form">Nouveau dossier</a>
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
            <a class="button button-primary" href="<%= request.getContextPath() %>/form">+ Ajouter un patient</a>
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
                <label>
                    <span class="patient-id" style="position:absolute;left:-10000px">Rechercher un patient</span>
                    <input class="search" id="patient-search" type="search" placeholder="Rechercher un patient…" autocomplete="off">
                </label>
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
                            <tr><th>N° dossier</th><th>Patient</th><th>Date de naissance</th><th>Genre</th><th>Téléphone</th><th>Adresse</th><th>Actions</th></tr>
                        </thead>
                        <tbody id="patient-rows">
                            <% for (Patient patient : patients) {
                                String fullName = patient.getPrenom() + " " + patient.getNom();
                                String searchText = fullName + " " + patient.getTelephone() + " " + patient.getAdresse();
                            %>
                                <tr data-patient-row data-search="<%= HtmlUtil.escape(searchText) %>">
                                    <td class="patient-id">#<%= patient.getId() %></td>
                                    <td><a class="patient-name" href="<%= request.getContextPath() %>/detail?id=<%= patient.getId() %>"><%= HtmlUtil.escape(fullName) %></a></td>
                                    <td><%= java.time.LocalDate.parse(patient.getDateNaissance()).format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy")) %></td>
                                    <td><span class="gender"><%= "F".equals(patient.getGenre()) ? "Femme" : "Homme" %></span></td>
                                    <td><%= HtmlUtil.escape(patient.getTelephone()) %></td>
                                    <td><%= HtmlUtil.escape(patient.getAdresse()) %></td>
                                    <td>
                                        <div class="row-actions">
                                            <a class="action-link" href="<%= request.getContextPath() %>/detail?id=<%= patient.getId() %>">Voir</a>
                                            <a class="action-link" href="<%= request.getContextPath() %>/edit?id=<%= patient.getId() %>">Modifier</a>
                                            <form class="delete-form" action="<%= request.getContextPath() %>/delete" method="post" onsubmit="return confirm('Supprimer définitivement ce dossier ?');">
                                                <input type="hidden" name="id" value="<%= patient.getId() %>">
                                                <button class="delete-button" type="submit">Supprimer</button>
                                            </form>
                                        </div>
                                    </td>
                                </tr>
                            <% } %>
                            <tr id="no-results" hidden><td colspan="7" class="empty-state">Aucun patient ne correspond à cette recherche.</td></tr>
                        </tbody>
                    </table>
                </div>
            <% } %>
        </section>
        <p class="footer-note">La recherche porte sur le nom, le téléphone et l’adresse.</p>
    </main>

    <script>
        const searchInput = document.getElementById("patient-search");
        if (searchInput) {
            const rows = Array.from(document.querySelectorAll("[data-patient-row]"));
            const noResults = document.getElementById("no-results");
            const count = document.getElementById("visible-count");
            searchInput.addEventListener("input", () => {
                const query = searchInput.value.trim().toLocaleLowerCase("fr");
                let visible = 0;
                rows.forEach((row) => {
                    const matches = row.dataset.search.toLocaleLowerCase("fr").includes(query);
                    row.hidden = !matches;
                    if (matches) visible++;
                });
                noResults.hidden = visible !== 0;
                count.textContent = visible;
            });
        }
    </script>
</body>
</html>
