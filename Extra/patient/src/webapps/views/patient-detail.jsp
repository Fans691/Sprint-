<%@ page contentType="text/html;charset=UTF-8" language="java" %>
    <%@ page import="mg.itu.patient.model.Patient" %>
        <%@ page import="mg.itu.patient.view.HtmlUtil" %>
            <% Patient patient=(Patient) request.getAttribute("patient"); String fullName=patient.getPrenom() + " " +
                patient.getNom(); String telephone=patient.getTelephone()==null || patient.getTelephone().isEmpty()
                ? "Non renseigné" : patient.getTelephone(); String adresse=patient.getAdresse()==null ||
                patient.getAdresse().isEmpty() ? "Non renseignée" : patient.getAdresse(); String qrCode=(String)
                request.getAttribute("qrCode"); Object qrCodeError=request.getAttribute("qrCodeError"); %>
                <!DOCTYPE html>
                <html lang="fr">

                <head>
                    <meta charset="UTF-8">
                    <meta name="viewport" content="width=device-width, initial-scale=1">
                    <title>
                        <%= HtmlUtil.escape(fullName) %> | Cabinet médical
                    </title>
                    <%@ include file="styles.jspf" %>
                </head>

                <body>
                    <header class="site-header">
                        <div class="header-inner">
                            <a class="brand" href="<%= request.getContextPath() %>/">
                                <span class="brand-mark" aria-hidden="true">C</span>
                                <span><span class="brand-name">Cabinet médical</span><span class="brand-caption">Gestion
                                        des dossiers</span></span>
                            </a>
                            <nav class="main-nav" aria-label="Navigation principale">
                                <a class="active" href="<%= request.getContextPath() %>/patients">Patients</a>
                                <a href="<%= request.getContextPath() %>/form">Nouveau dossier</a>
                            </nav>
                        </div>
                    </header>

                    <main class="page">
                        <p class="eyebrow"><a class="action-link" href="<%= request.getContextPath() %>/patients">←
                                Retour à la liste</a></p>
                        <div class="page-heading">
                            <div>
                                <p class="eyebrow">Dossier patient · #<%= patient.getId() %>
                                </p>
                                <h1>
                                    <%= HtmlUtil.escape(fullName) %>
                                </h1>
                                <p class="page-intro">Informations enregistrées dans le dossier du patient.</p>
                            </div>
                            <a class="button button-primary"
                                href="<%= request.getContextPath() %>/edit?id=<%= patient.getId() %>">Modifier le
                                dossier</a>
                        </div>

                        <section class="panel detail-panel" aria-labelledby="detail-title">
                            <div class="detail-heading">
                                <h2 id="detail-title">Informations personnelles</h2>
                                <p>Identifiant du dossier : #<%= patient.getId() %>
                                </p>
                            </div>
                            <dl class="detail-grid">
                                <div class="detail-item">
                                    <dt>Prénom</dt>
                                    <dd>
                                        <%= HtmlUtil.escape(patient.getPrenom()) %>
                                    </dd>
                                </div>
                                <div class="detail-item">
                                    <dt>Nom</dt>
                                    <dd>
                                        <%= HtmlUtil.escape(patient.getNom()) %>
                                    </dd>
                                </div>
                                <div class="detail-item">
                                    <dt>Date de naissance</dt>
                                    <dd>
                                        <%= java.time.LocalDate.parse(patient.getDateNaissance()).format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy"))
                                            %>
                                    </dd>
                                </div>
                                <div class="detail-item">
                                    <dt>Genre</dt>
                                    <dd>
                                        <%= "F" .equals(patient.getGenre()) ? "Femme" : "Homme" %>
                                    </dd>
                                </div>
                                <div class="detail-item">
                                    <dt>Téléphone</dt>
                                    <dd>
                                        <%= HtmlUtil.escape(telephone) %>
                                    </dd>
                                </div>
                                <div class="detail-item">
                                    <dt>Adresse / ville</dt>
                                    <dd>
                                        <%= HtmlUtil.escape(adresse) %>
                                    </dd>
                                </div>
                            </dl>
                            <section class="qr-code-panel" aria-labelledby="qr-code-title">
                                <div>
                                    <h2 id="qr-code-title">QR code du patient</h2>
                                    <p>Identifiant du dossier : #<%= patient.getId() %>
                                    </p>
                                </div>
                                <% if (qrCode !=null) { %>
                                    <img class="qr-code-image" src="data:image/png;base64,<%= qrCode %>"
                                        alt="QR code du dossier de <%= HtmlUtil.escape(fullName) %>">
                                    <% } else { %>
                                        <p class="error-message" role="alert">
                                            <%= HtmlUtil.escape(qrCodeError==null ? "Le QR code est indisponible." :
                                                qrCodeError.toString()) %>
                                        </p>
                                        <% } %>
                            </section>
                            <div class="detail-actions">
                                <a class="button button-secondary"
                                    href="<%= request.getContextPath() %>/patients">Retour à la liste</a>
                                <form class="delete-form" action="<%= request.getContextPath() %>/delete" method="post"
                                    onsubmit="return confirm('Supprimer définitivement ce dossier ?');">
                                    <input type="hidden" name="id" value="<%= patient.getId() %>">
                                    <button class="button button-danger" type="submit">Supprimer le dossier</button>
                                </form>
                            </div>
                        </section>
                    </main>
                </body>

                </html>