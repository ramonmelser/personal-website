// Resolve paths relative to the JavaScript file
const scriptURL = document.currentScript.src;
const siteURL = new URL("../", scriptURL);

document.addEventListener("DOMContentLoaded", async () => {

  const publicationList = document.getElementById("publication-list");
  const latestPublication = document.getElementById("latest-publication");
  const relatedContainer = document.getElementById("related-publications");

  if (!publicationList && !latestPublication && !relatedContainer) return;

  const escapeHTML = (text = "") =>
    String(text ?? "").replace(/[&<>"']/g, char => ({
      "&": "&amp;",
      "<": "&lt;",
      ">": "&gt;",
      '"': "&quot;",
      "'": "&#39;"
    })[char]);

  // Standardize DOI formatting
  function normalizeDOI(doi = "") {
    return String(doi ?? "")
      .trim()
      .toLowerCase()
      .replace(/^https?:\/\/(dx\.)?doi\.org\//, "");
  }

  // Format author names
function formatAuthor(name) {

  const parts = name.trim().split(/\s+/);
  const surname = parts.pop();

  const initials = parts
    .map(n => n.charAt(0) + ".")
    .join(" ");

  const formatted = escapeHTML(
    `${surname}, ${initials}`
  );

  // Recognize full and abbreviated author names
  const isMe = /^(ramon|r\.?)\s+melser$/i.test(name.trim());

  return isMe
    ? `<strong>${formatted}</strong>`
    : formatted;
}
  // Format publication reference
  function formatReference(p) {

    const authors = [p.authors].flat()
      .map(formatAuthor)
      .join(", ");

    const journal = p.journal
      ? `<em>${escapeHTML(p.journal)}</em>`
      : "";

    const volume = p.volume
      ? `, <em>${escapeHTML(p.volume)}</em>`
      : "";

    const issue = p.issue
      ? `(${escapeHTML(p.issue)})`
      : "";

    const pages = p.first_page
      ? `, ${escapeHTML(p.first_page)}${
          p.last_page && p.last_page !== p.first_page
            ? "–" + escapeHTML(p.last_page)
            : ""
        }`
      : "";

    const doi = p.doi
      ? `<a class="publication-doi"
            href="${escapeHTML(p.doi)}"
            target="_blank"
            rel="noopener noreferrer">
            ${escapeHTML(p.doi)}
         </a>`
      : "";

    return `
      <div class="publication-entry" id="${escapeHTML(p.id)}">

        <div class="publication-reference">
          ${authors} (${escapeHTML(p.year)}).
          ${escapeHTML(p.title)}.
          ${journal}${volume}${issue}${pages}.
        </div>

        ${doi}

      </div>
    `;
  }

  try {

    // Load publication database
    const response = await fetch(
      new URL("data/publications.json", siteURL)
    );

    if (!response.ok) {
      throw new Error("Publication data unavailable");
    }

    const publications = await response.json();

    publications.sort((a, b) =>
      (b.date || "").localeCompare(a.date || "")
    );

    // Populate Publications page
    if (publicationList) {

      const years = [...new Set(
        publications.map(p => p.year)
      )];

      publicationList.innerHTML = years.map(year => `

        <section class="publication-year">

          <h2>${escapeHTML(year)}</h2>

          ${publications
            .filter(p => p.year === year)
            .map(formatReference)
            .join("")}

        </section>

      `).join("");

    }

    // Populate homepage
    if (latestPublication && publications.length > 0) {

      const latest = publications[0];

      latestPublication.innerHTML = `
        ${formatReference(latest)}

        <a class="publication-link"
           href="${new URL("publications.html", siteURL)}">
          View all publications →
        </a>
      `;

    }

    // Populate related publications on research pages
    if (relatedContainer) {

      const dois = (relatedContainer.dataset.dois || "")
        .split(",")
        .map(normalizeDOI)
        .filter(Boolean);

      const related = publications.filter(p =>
        p.doi && dois.includes(normalizeDOI(p.doi))
      );

      relatedContainer.innerHTML = related.length
        ? related.map(formatReference).join("")
        : "No related publications found.";

    }

    // Handle empty publication database
    if (publications.length === 0) {

      const message = "No publications available.";

      if (publicationList)
        publicationList.textContent = message;

      if (latestPublication)
        latestPublication.textContent = message;

      if (relatedContainer)
        relatedContainer.textContent = message;

    }

  } catch (error) {

    const message = "Publication record temporarily unavailable.";

    if (publicationList)
      publicationList.textContent = message;

    if (latestPublication)
      latestPublication.textContent = message;

    if (relatedContainer)
      relatedContainer.textContent = message;

    console.error(error);

  }

});