library(jsonlite)
library(scholar)

# Author information
orcid <- "0000-0003-1759-774X"
scholar_id <- "qiDw4gkAAAAJ"

# Normalize titles for duplicate detection
normalize_title <- function(x) {
  gsub("[^[:alnum:]]", "", tolower(x))
}

# Safely extract optional metadata
value <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x[1])) {
    return(NULL)
  }
  x[1]
}

# --------------------------------------------------
# 1. Retrieve publications from OpenAlex
# --------------------------------------------------

author <- fromJSON(paste0(
  "https://api.openalex.org/authors/orcid:", orcid
))

url <- paste0(
  "https://api.openalex.org/works?",
  "filter=author.id:", basename(author$id),
  ",type:article",
  "&sort=publication_date:desc",
  "&per_page=100"
)

works <- fromJSON(url, simplifyVector = FALSE)$results

openalex_pubs <- lapply(works, function(w) {

  list(
    id = basename(w$id),
    title = w$title,
    authors = vapply(
      w$authorships,
      function(a) a$author$display_name,
      character(1)
    ),
    date = w$publication_date,
    year = w$publication_year,
    journal = w$primary_location$source$display_name,
    volume = w$biblio$volume,
    issue = w$biblio$issue,
    first_page = w$biblio$first_page,
    last_page = w$biblio$last_page,
    doi = w$doi
  )

})

message(length(openalex_pubs), " OpenAlex articles retrieved.")

# --------------------------------------------------
# 2. Retrieve publications from Google Scholar
# --------------------------------------------------

scholar_data <- tryCatch(
  scholar::get_publications(scholar_id),
  error = function(e) {
    warning("Google Scholar retrieval failed: ", e$message)
    NULL
  }
)

scholar_pubs <- list()

if (!is.null(scholar_data) && nrow(scholar_data) > 0) {

  # Exclude records without a publication venue
  scholar_data <- scholar_data[
    !is.na(scholar_data$journal) &
      nzchar(trimws(scholar_data$journal)),
  ]

  scholar_pubs <- lapply(seq_len(nrow(scholar_data)), function(i) {

    w <- scholar_data[i, ]

    list(
      id = paste0("scholar_", w$pubid),
      title = w$title,
      authors = trimws(strsplit(w$author, ",")[[1]]),
      date = NULL,
      year = value(as.integer(w$year)),
      journal = value(w$journal),
      volume = NULL,
      issue = NULL,
      first_page = NULL,
      last_page = NULL,
      doi = NULL
    )

  })

}

message(length(scholar_pubs), " Google Scholar records retrieved.")

# --------------------------------------------------
# 3. Combine and remove duplicates
# --------------------------------------------------

# OpenAlex records are placed first so that their
# more complete metadata is retained preferentially

publications <- c(openalex_pubs, scholar_pubs)

titles <- vapply(
  publications,
  function(w) normalize_title(w$title),
  character(1)
)

dois <- vapply(publications, function(w) {
  if (is.null(w$doi)) return("")
  tolower(sub("^https?://(dx\\.)?doi\\.org/", "", w$doi))
}, character(1))

duplicates <- duplicated(titles) |
  (nzchar(dois) & duplicated(dois))

publications <- publications[!duplicates]

message(sum(duplicates), " duplicate records removed.")

# Exclude errata and correction notices
exclude <- vapply(publications, function(w) {
  grepl(
    "^\\s*(erratum|errata|correction|corrigendum|publisher correction|author correction)\\b",
    w$title,
    ignore.case = TRUE
  )
}, logical(1))

publications <- publications[!exclude]

message(sum(exclude), " correction notices removed.")



# Manual metadata correction for PhD thesis
thesis <- pubs$id == "scholar_YsMSGLbcyi4C"

pubs$authors[thesis] <- "Ramon Melser"
pubs$doi[thesis] <- "https://doi.org/10.14288/1.0449780"

print(pubs[thesis, c("title", "authors", "doi")])

# Manual publication metadata corrections
publications <- lapply(publications, function(w) {

  if (normalize_title(w$title) == normalize_title(
    "Enhanced assessment of boreal vegetation productivity using integrated satellite-derived datasets and analysis approaches"
  )) {
    w$authors <- "Ramon Melser"
    w$doi <- "https://doi.org/10.14288/1.0449780"
    w$journal <- "PhD dissertation, University of British Columbia"
  }

  w
})

# --------------------------------------------------
# 4. Sort publications from newest to oldest
# --------------------------------------------------

dates <- vapply(publications, function(w) {

  if (!is.null(w$date)) return(w$date)
  if (!is.null(w$year)) return(paste0(w$year, "-01-01"))

  "0000-01-01"

}, character(1))

publications <- publications[
  order(dates, decreasing = TRUE)
]

# --------------------------------------------------
# 5. Save publication records
# --------------------------------------------------

dir.create("data", showWarnings = FALSE)

write_json(
  publications,
  "data/publications.json",
  pretty = TRUE,
  auto_unbox = TRUE,
  null = "null"
)

message(length(publications), " unique publications saved.")