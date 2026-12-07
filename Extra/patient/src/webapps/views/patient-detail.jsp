<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="mg.itu.patient.model.Patient" %>
<%@ page import="mg.itu.patient.view.HtmlUtil" %>
<%
    Patient patient = (Patient) request.getAttribute("patient");
    String fullName = patient.getPrenom() + " " + patient.getNom();
    String telephone = patient.getTelephone() == null || patient.getTelephone().isEmpty()
            ? "Non renseigné" : patient.getTelephone();
    String adresse = patient.getAdresse() == null || patient.getAdresse().isEmpty()
            ? "Non renseignée" : patient.getAdresse();
    String email = patient.getEmail() == null || patient.getEmail().isEmpty()
            ? "Non renseigné" : patient.getEmail();
    String cdnUrl = (String) request.getAttribute("cdnUrl");
    if (cdnUrl == null) cdnUrl = "http://localhost:7777";
    String qrImageUrl = cdnUrl + "/patients/" + patient.getId() + "/qrcode/" + patient.getId() + "-qrcode.jpg";
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><%= HtmlUtil.escape(fullName) %> | Cabinet médical</title>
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
        <p class="eyebrow"><a class="action-link" href="<%= request.getContextPath() %>/patients">&larr; Retour à la liste</a></p>
        <div class="page-heading">
            <div>
                <p class="eyebrow">Dossier patient &middot; #<%= patient.getId() %></p>
                <h1><%= HtmlUtil.escape(fullName) %></h1>
                <p class="page-intro">Informations enregistrées dans le dossier du patient.</p>
            </div>
            <a class="button button-primary" href="<%= request.getContextPath() %>/patient-edit?id=<%= patient.getId() %>">Modifier le dossier</a>
        </div>

        <section class="panel detail-panel" aria-labelledby="detail-title">
            <div class="detail-heading">
                <h2 id="detail-title">Informations personnelles</h2>
                <p>Identifiant du dossier : #<%= patient.getId() %></p>
            </div>
            <dl class="detail-grid">
                <div class="detail-item">
                    <dt>Prénom</dt>
                    <dd><%= HtmlUtil.escape(patient.getPrenom()) %></dd>
                </div>
                <div class="detail-item">
                    <dt>Nom</dt>
                    <dd><%= HtmlUtil.escape(patient.getNom()) %></dd>
                </div>
                <div class="detail-item">
                    <dt>Date de naissance</dt>
                    <dd><%= java.time.LocalDate.parse(patient.getDateNaissance()).format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy")) %></dd>
                </div>
                <div class="detail-item">
                    <dt>Sexe</dt>
                    <dd><%= "F".equals(patient.getSexe()) ? "Féminin" : "Masculin" %></dd>
                </div>
                <div class="detail-item">
                    <dt>Email</dt>
                    <dd><%= HtmlUtil.escape(email) %></dd>
                </div>
                <div class="detail-item">
                    <dt>Téléphone</dt>
                    <dd><%= HtmlUtil.escape(telephone) %></dd>
                </div>
                <div class="detail-item">
                    <dt>Adresse / ville</dt>
                    <dd><%= HtmlUtil.escape(adresse) %></dd>
                </div>
            </dl>

            <section class="qr-code-panel" aria-labelledby="qr-code-title">
                <div>
                    <h2 id="qr-code-title">QR code du patient</h2>
                    <p>Scannez pour accéder à la fiche statique du patient.</p>
                </div>
                <div id="qr-container">
                    <p id="qr-loading">Génération du QR code en cours&hellip;</p>
                    <img id="qr-image" class="qr-code-image" style="display:none"
                         src="<%= HtmlUtil.escape(qrImageUrl) %>?t=<%= System.currentTimeMillis() %>"
                         alt="QR code du dossier de <%= HtmlUtil.escape(fullName) %>">
                    <p id="qr-error" class="error-message" style="display:none" role="alert">
                        QR code indisponible. Vérifiez que RabbitMQ, le consommateur Python et le serveur CDN sont en marche.
                    </p>
                </div>
            </section>

            <div class="detail-actions">
                <a class="button button-secondary" href="<%= request.getContextPath() %>/patients">Retour à la liste</a>
                <form class="delete-form" action="<%= request.getContextPath() %>/patient-delete" method="post"
                      onsubmit="return confirm('Supprimer définitivement ce dossier ?');">
                    <input type="hidden" name="id" value="<%= patient.getId() %>">
                    <button class="button button-danger" type="submit">Supprimer le dossier</button>
                </form>
            </div>
        </section>
    </main>

    <script>
        (function() {
            var img = document.getElementById("qr-image");
            var loading = document.getElementById("qr-loading");
            var errorMsg = document.getElementById("qr-error");
            var baseUrl = "<%= HtmlUtil.escape(qrImageUrl) %>";
            var maxRetries = 10;
            var retryInterval = 2000;
            var attempt = 0;

            function tryLoad() {
                attempt++;
                img.src = baseUrl + "?t=" + Date.now();
            }

            img.onload = function() {
                loading.style.display = "none";
                errorMsg.style.display = "none";
                img.style.display = "block";
            };

            img.onerror = function() {
                if (attempt < maxRetries) {
                    setTimeout(tryLoad, retryInterval);
                } else {
                    loading.style.display = "none";
                    errorMsg.style.display = "block";
                    img.style.display = "none";
                }
            };

            tryLoad();
        })();
    </script>
</body>
</html>
